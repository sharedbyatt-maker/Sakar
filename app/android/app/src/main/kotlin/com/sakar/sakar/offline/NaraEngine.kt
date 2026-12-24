package com.sakar.sakar.offline

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtLoggingLevel
import ai.onnxruntime.OrtSession
import android.annotation.SuppressLint
import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import android.media.PlaybackParams
import android.os.Handler
import android.os.Looper
import android.os.StatFs
import android.os.SystemClock
import android.webkit.RenderProcessGoneDetail
import android.webkit.WebView
import android.webkit.WebViewClient
import org.eimg.mboard.translation.ModelPack
import org.eimg.mboard.translation.ModelTransfer
import org.json.JSONArray
import org.json.JSONObject
import java.io.File
import java.nio.FloatBuffer
import java.nio.LongBuffer
import java.security.MessageDigest
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledFuture
import java.util.concurrent.ScheduledThreadPoolExecutor
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicReference
import java.util.zip.ZipFile
import kotlin.math.abs

/**
 * Offline Burmese TTS Engine powered by Nara Mini v1 (Apache 2.0) via ONNX Runtime.
 * Adapted from MBoard (MIT License).
 *
 * - Downloads/verifies optional voice packs (~56 MB each) into app-private storage.
 * - Uses an isolated offline WebView (zero network, zero file access) for Burmese + English G2P.
 * - Streams 24 kHz mono PCM via AudioTrack with overlap-add window crossfading.
 * - Auto-releases ONNX sessions after 30 s idle to keep RAM light on 3–4 GB Android devices.
 */
internal class NaraEngine(context: Context) {
    private val app = context.applicationContext
    private val prefs = app.getSharedPreferences("sakar_offline_ai", Context.MODE_PRIVATE)
    private val main = Handler(Looper.getMainLooper())
    private val voiceRoot = File(app.filesDir, "voices-v1")
    private val downloadExecutor = Executors.newSingleThreadExecutor()
    private val renderExecutor = Executors.newSingleThreadExecutor()
    private val idleScheduler = ScheduledThreadPoolExecutor(1) { r ->
        Thread(r, "sakar-nara-idle").apply { isDaemon = true }
    }

    data class VoiceSpec(
        val id: String,
        val title: String,
        val female: Boolean,
        val zip: ModelPack.Part,
        val sizes: Map<String, Long>,
    ) {
        fun folder(root: File) = File(root, id)
        fun partial(root: File) = File(root, zip.name)
        fun staging(root: File) = File(root, "$id.tmp")
        fun ready(root: File): Boolean = sizes.all { (name, size) ->
            File(folder(root), name).let { it.isFile && it.length() == size }
        }
    }

    private val specs: List<VoiceSpec> = loadCatalog()

    @Volatile
    private var activeDownload: ModelPack.Work? = null

    @Volatile
    private var activeCancel = AtomicBoolean(false)

    @Volatile
    private var activeTrack: AudioTrack? = null

    private val activeOnDone = AtomicReference<((String?) -> Unit)?>(null)

    private var webView: WebView? = null
    private var webReady = false
    private var pendingPronounce: (() -> Unit)? = null

    private var loadedModel: NaraModel? = null
    private var loadedVoiceId: String? = null
    private var idleFuture: ScheduledFuture<*>? = null

    private fun loadCatalog(): List<VoiceSpec> {
        val meta = mapOf(
            "htet-myat" to ("Htet Myat" to false),
            "shoon" to ("Shoon" to true),
            "thazin" to ("Thazin" to true),
            "ko-banyar" to ("Ko Banyar" to false),
        )
        return try {
            app.assets.open("voices/catalog.json").bufferedReader().use { reader ->
                val arr = JSONArray(reader.readText())
                List(arr.length()) { i ->
                    val obj = arr.getJSONObject(i)
                    val id = obj.getString("id")
                    val (title, female) = meta[id] ?: (id to false)
                    val files = obj.getJSONArray("files")
                    val sizes = (0 until files.length()).associate { j ->
                        val f = files.getJSONObject(j)
                        f.getString("name") to f.getLong("size")
                    }
                    VoiceSpec(
                        id = id,
                        title = title,
                        female = female,
                        zip = ModelPack.Part(
                            "nara-$id-mixed.zip",
                            obj.getLong("bytes"),
                            obj.getString("sha256"),
                        ),
                        sizes = sizes,
                    )
                }
            }
        } catch (_: Exception) {
            emptyList()
        }
    }

    fun getSelectedVoiceId(): String? {
        val saved = prefs.getString(KEY_SELECTED_VOICE, null)
        val match = specs.firstOrNull { it.id == saved && it.ready(voiceRoot) }
        return match?.id ?: specs.firstOrNull { it.ready(voiceRoot) }?.id
    }

    fun hasInstalledVoice(): Boolean = getSelectedVoiceId() != null

    fun listVoices(): List<Map<String, Any>> {
        val selected = getSelectedVoiceId()
        return specs.map { v ->
            mapOf(
                "id" to v.id,
                "title" to v.title,
                "female" to v.female,
                "bytes" to v.zip.bytes,
                "installed" to v.ready(voiceRoot),
                "selected" to (v.id == selected),
            )
        }
    }

    fun selectVoice(id: String): Boolean {
        val spec = specs.firstOrNull { it.id == id } ?: return false
        if (!spec.ready(voiceRoot)) return false
        prefs.edit().putString(KEY_SELECTED_VOICE, id).apply()
        if (loadedVoiceId != id) {
            releaseModelAsync()
        }
        return true
    }

    fun deleteVoice(id: String): Boolean {
        val spec = specs.firstOrNull { it.id == id } ?: return false
        if (loadedVoiceId == id) {
            stop()
            releaseModelSync()
        }
        val ok = spec.folder(voiceRoot).deleteRecursively()
        spec.partial(voiceRoot).delete()
        spec.staging(voiceRoot).deleteRecursively()
        if (prefs.getString(KEY_SELECTED_VOICE, null) == id) {
            val fallback = specs.firstOrNull { it.id != id && it.ready(voiceRoot) }?.id
            prefs.edit().putString(KEY_SELECTED_VOICE, fallback).apply()
        }
        return ok
    }

    fun cancelDownload() {
        activeDownload?.cancelled = true
    }

    fun downloadVoice(
        id: String,
        onProgress: (percent: Int) -> Unit,
        onDone: (error: String?) -> Unit,
    ) {
        val spec = specs.firstOrNull { it.id == id }
        if (spec == null) {
            onDone("Voice not found")
            return
        }
        if (activeDownload != null) {
            onDone("Download already in progress")
            return
        }
        if (!spec.ready(voiceRoot)) {
            voiceRoot.mkdirs()
            val avail = runCatching { StatFs(voiceRoot.absolutePath).availableBytes }
                .getOrDefault(Long.MAX_VALUE)
            if (avail < MIN_VOICE_FREE_BYTES) {
                main.post {
                    onDone("ဖုန်း Storage မလောက်ပါ — အနည်းဆုံး 150 MB လွတ်အောင် ရှင်းပြီး ပြန်စမ်းပါ။")
                }
                return
            }
        }
        val work = ModelPack.Work(spec.zip.bytes) { pct, _ ->
            main.post { onProgress(pct) }
        }
        activeDownload = work
        downloadExecutor.execute {
            try {
                voiceRoot.mkdirs()
                val staging = spec.staging(voiceRoot)
                val partial = spec.partial(voiceRoot)
                val folder = spec.folder(voiceRoot)
                staging.deleteRecursively()
                if (spec.ready(voiceRoot)) {
                    partial.delete()
                } else {
                    if (partial.length() > spec.zip.bytes) partial.delete()
                    ModelTransfer().fetch(spec.zip, partial, work, VOICES_BASE_URL)
                    verifySha256(partial, spec.zip.bytes, spec.zip.hash, work)
                    check(staging.mkdirs()) { "Unable to create staging dir" }
                    val buffer = ByteArray(128 * 1024)
                    try {
                        ZipFile(partial).use { zf ->
                            for ((name, size) in spec.sizes) {
                                val entry = requireNotNull(zf.getEntry(name)) { "Missing $name" }
                                require(entry.size == size) { "Size mismatch for $name" }
                                zf.getInputStream(entry).use { input ->
                                    File(staging, name).outputStream().use { out ->
                                        var written = 0L
                                        while (true) {
                                            work.check()
                                            val n = input.read(buffer)
                                            if (n < 0) break
                                            written += n
                                            require(written <= size)
                                            out.write(buffer, 0, n)
                                        }
                                        require(written == size)
                                        out.fd.sync()
                                    }
                                }
                            }
                        }
                        work.check()
                        folder.deleteRecursively()
                        check(staging.renameTo(folder)) { "Failed to publish voice pack" }
                        partial.delete()
                    } finally {
                        staging.deleteRecursively()
                    }
                }
                if (prefs.getString(KEY_SELECTED_VOICE, null) == null ||
                    specs.none { it.id == prefs.getString(KEY_SELECTED_VOICE, null) && it.ready(voiceRoot) }
                ) {
                    prefs.edit().putString(KEY_SELECTED_VOICE, id).apply()
                }
                main.post { onDone(null) }
            } catch (_: java.util.concurrent.CancellationException) {
                main.post { onDone("Cancelled") }
            } catch (e: Throwable) {
                spec.partial(voiceRoot).delete()
                main.post { onDone(e.message ?: "Download failed") }
            } finally {
                activeDownload = null
            }
        }
    }

    private fun verifySha256(file: File, expectedSize: Long, expectedHex: String, work: ModelPack.Work) {
        require(file.length() == expectedSize) { "Unexpected archive size" }
        val md = MessageDigest.getInstance("SHA-256")
        val buf = ByteArray(128 * 1024)
        file.inputStream().use { input ->
            while (true) {
                work.check()
                val n = input.read(buf)
                if (n < 0) break
                md.update(buf, 0, n)
            }
        }
        val actual = md.digest().joinToString("") { "%02x".format(it) }
        if (actual != expectedHex) {
            file.delete()
            throw ModelTransfer.InvalidModel()
        }
    }

    @SuppressLint("SetJavaScriptEnabled")
    private fun ensureFrontend(onReady: () -> Unit) {
        main.post {
            if (webReady && webView != null) {
                onReady()
                return@post
            }
            pendingPronounce = onReady
            if (webView != null) return@post
            try {
                val view = WebView(app)
                webView = view
                view.settings.apply {
                    blockNetworkLoads = true
                    allowFileAccess = false
                    allowContentAccess = false
                    javaScriptEnabled = true
                }
                view.webViewClient = object : WebViewClient() {
                    override fun onPageFinished(v: WebView, url: String) {
                        if (v !== webView || url != PAGE_URL) return
                        webReady = true
                        val action = pendingPronounce
                        pendingPronounce = null
                        action?.invoke()
                    }

                    override fun onRenderProcessGone(
                        v: WebView,
                        detail: RenderProcessGoneDetail,
                    ): Boolean {
                        if (v === webView) {
                            webReady = false
                            webView = null
                            v.destroy()
                        }
                        return true
                    }
                }
                view.loadUrl(PAGE_URL)
            } catch (e: Throwable) {
                val action = pendingPronounce
                pendingPronounce = null
                finishCurrent(e.message ?: "Unable to start G2P engine")
                action?.let {}
            }
        }
    }

    fun speak(text: String, speed: Double, onDone: (String?) -> Unit) {
        val trimmed = text.trim()
        if (trimmed.isEmpty()) {
            onDone(null)
            return
        }
        val voiceId = getSelectedVoiceId()
        val spec = specs.firstOrNull { it.id == voiceId }
        if (spec == null) {
            onDone("No offline Burmese voice installed")
            return
        }
        stop()
        val cancel = AtomicBoolean(false)
        activeCancel = cancel
        activeOnDone.set(onDone)
        cancelIdleRelease()

        val clampedSpeed = speed.toFloat().coerceIn(0.6f, 1.5f)
        val clippedText = if (trimmed.length > 1200) trimmed.take(1200) else trimmed

        ensureFrontend {
            if (cancel.get()) return@ensureFrontend
            val view = webView ?: return@ensureFrontend finishCurrent("G2P WebView unavailable")
            val js = "readingPhrases(${JSONObject.quote(clippedText)}, phonemize)"
            view.evaluateJavascript(js) { rawJson ->
                if (cancel.get()) return@evaluateJavascript
                val parsed = try {
                    JSONArray(rawJson)
                } catch (_: Exception) {
                    null
                }
                if (parsed == null || parsed.length() == 0) {
                    finishCurrent(null)
                    return@evaluateJavascript
                }
                renderExecutor.execute {
                    try {
                        val model = acquireModel(spec)
                        playStream(model, parsed, clampedSpeed, cancel)
                        finishCurrent(null)
                    } catch (_: IllegalStateException) {
                        finishCurrent(null)
                    } catch (e: Throwable) {
                        finishCurrent(e.message ?: "Speech synthesis failed")
                    } finally {
                        scheduleIdleRelease()
                    }
                }
            }
        }
    }

    fun stop() {
        activeCancel.set(true)
        pendingPronounce = null
        // Never call track.release() from another thread while renderExecutor may be inside write().
        // Only signal pause/flush/stop here; release() happens exclusively in playStream()'s finally.
        val track = activeTrack
        if (track != null) {
            runCatching {
                track.pause()
                track.flush()
                track.stop()
            }
        }
        val cb = activeOnDone.getAndSet(null)
        if (cb != null) {
            main.post { cb(null) }
        }
    }

    private fun finishCurrent(error: String?) {
        val cb = activeOnDone.getAndSet(null)
        if (cb != null) {
            main.post { cb(error) }
        }
    }

    private fun playStream(
        model: NaraModel,
        phrases: JSONArray,
        speed: Float,
        cancel: AtomicBoolean,
    ) {
        val minBuf = AudioTrack.getMinBufferSize(
            SAMPLE_RATE,
            AudioFormat.CHANNEL_OUT_MONO,
            AudioFormat.ENCODING_PCM_16BIT,
        )
        val track = AudioTrack.Builder()
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build(),
            )
            .setAudioFormat(
                AudioFormat.Builder()
                    .setSampleRate(SAMPLE_RATE)
                    .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                    .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                    .build(),
            )
            .setTransferMode(AudioTrack.MODE_STREAM)
            .setBufferSizeInBytes(maxOf(16384, minBuf * 2))
            .build()

        var started = false
        var totalFrames = 0L
        try {
            if (speed != 1f) {
                runCatching {
                    track.playbackParams = PlaybackParams()
                        .setSpeed(speed)
                        .setPitch(1f)
                        .setAudioFallbackMode(PlaybackParams.AUDIO_FALLBACK_MODE_DEFAULT)
                }
            }
            if (cancel.get()) return
            activeTrack = track

            model.render(phrases, cancel) { samples ->
                if (cancel.get()) return@render
                var offset = 0
                while (offset < samples.size && !cancel.get()) {
                    val written = track.write(
                        samples,
                        offset,
                        samples.size - offset,
                        AudioTrack.WRITE_BLOCKING,
                    )
                    if (written <= 0) break
                    if (!started) {
                        started = true
                        track.play()
                    }
                    offset += written
                    totalFrames += written
                }
            }

            // Wait cleanly until AudioTrack drains remaining buffered PCM.
            if (started && !cancel.get()) {
                val deadline = SystemClock.uptimeMillis() + 10_000L
                while (!cancel.get() && SystemClock.uptimeMillis() < deadline) {
                    val head = runCatching { track.playbackHeadPosition.toLong() and 0xFFFFFFFFL }
                        .getOrDefault(totalFrames)
                    if (head >= totalFrames) break
                    Thread.sleep(25)
                }
            }
        } finally {
            activeTrack = null
            runCatching { track.pause() }
            runCatching { track.flush() }
            runCatching { track.stop() }
            runCatching { track.release() }
        }
    }

    @Synchronized
    private fun acquireModel(spec: VoiceSpec): NaraModel {
        val current = loadedModel
        if (current != null && loadedVoiceId == spec.id) return current
        current?.close()
        val created = NaraModel(spec.folder(voiceRoot))
        loadedModel = created
        loadedVoiceId = spec.id
        return created
    }

    private fun cancelIdleRelease() {
        idleFuture?.cancel(false)
        idleFuture = null
    }

    private fun scheduleIdleRelease() {
        cancelIdleRelease()
        idleFuture = idleScheduler.schedule({ releaseModelAsync() }, 30, TimeUnit.SECONDS)
    }

    private fun releaseModelAsync() {
        renderExecutor.execute { releaseModelSync() }
    }

    @Synchronized
    private fun releaseModelSync() {
        loadedModel?.close()
        loadedModel = null
        loadedVoiceId = null
    }

    fun close() {
        cancelDownload()
        stop()
        cancelIdleRelease()
        releaseModelAsync()
        main.post {
            webView?.destroy()
            webView = null
            webReady = false
        }
    }

    private class NaraModel(private val folder: File) : AutoCloseable {
        private val env = OrtEnvironment.getEnvironment(
            OrtLoggingLevel.ORT_LOGGING_LEVEL_FATAL,
            "Sakar",
        )
        private val voice = File(folder, "voice.json").bufferedReader()
            .use { JSONObject(it.readText()) }
        private val vocab = voice.getJSONObject("vocab")
        private val centers = voice.getJSONArray("centers")
        private val styles = voice.getJSONArray("styles")

        private fun openSession(name: String): OrtSession =
            OrtSession.SessionOptions().use { opts ->
                opts.setIntraOpNumThreads(3)
                opts.setInterOpNumThreads(1)
                opts.setCPUArenaAllocator(false)
                opts.setMemoryPatternOptimization(false)
                opts.setSessionLogLevel(OrtLoggingLevel.ORT_LOGGING_LEVEL_FATAL)
                opts.addConfigEntry("session.intra_op.allow_spinning", "0")
                env.createSession(File(folder, "$name.onnx").absolutePath, opts)
            }

        private val encoder = openSession("encoder")
        private val decoder = try {
            openSession("decoder")
        } catch (t: Throwable) {
            encoder.close()
            throw t
        }

        private class Phrase(
            val style: FloatArray,
            val frames: IntArray,
            val tokens: Int,
            val prosody: FloatArray,
            val text: FloatArray,
        ) {
            var position = 0
            var overlap: FloatArray? = null
            var gain = 0f
        }

        private fun styleTensor(value: FloatArray) = OnnxTensor.createTensor(
            env,
            FloatBuffer.wrap(value),
            longArrayOf(1, value.size.toLong()),
        )

        private fun encode(symbols: List<String>): Phrase? {
            val ids = symbols.joinToString(" ").mapNotNull { ch ->
                vocab.optLong(ch.toString(), -1).takeIf { it >= 0 }
            }
            if (ids.isEmpty() || ids.size > 508) return null
            val index = (0 until centers.length()).minBy { abs(centers.getInt(it) - ids.size) }
            val values = styles.getJSONArray(index)
            val style = FloatArray(values.length()) { values.getDouble(it).toFloat() }
            val input = longArrayOf(0, *ids.toLongArray(), 0)
            OnnxTensor.createTensor(env, LongBuffer.wrap(input), longArrayOf(1, input.size.toLong()))
                .use { tokens ->
                    styleTensor(style).use { vector ->
                        encoder.run(mapOf("tokens" to tokens, "style" to vector)).use { result ->
                            fun output(key: String) = result.get(key).get() as OnnxTensor
                            fun floats(key: String): FloatArray {
                                val data = output(key).floatBuffer
                                return FloatArray(data.remaining()).also { data.get(it) }
                            }
                            val durations = output("durations").longBuffer
                            val counts = IntArray(input.size) {
                                durations.get().toInt().coerceIn(1, 6000)
                            }
                            val total = counts.sum()
                            if (total > 6000) return null
                            val frames = IntArray(total)
                            var pos = 0
                            counts.forEachIndexed { i, n ->
                                frames.fill(i, pos, pos + n)
                                pos += n
                            }
                            return Phrase(style, frames, input.size, floats("prosody"), floats("text"))
                        }
                    }
                }
        }

        private fun decodeWindow(phrase: Phrase, cancel: AtomicBoolean): ShortArray {
            val frames = phrase.frames.size
            val step = 88
            val hop = 600
            val fade = 240
            val pos = phrase.position
            check(!cancel.get())
            val end = minOf(pos + step, frames)
            val left = maxOf(0, pos - 10)
            val right = minOf(frames, end + 10)

            fun expand(features: FloatArray): OnnxTensor {
                val channels = features.size / phrase.tokens
                val width = right - left
                val data = FloatArray(channels * width)
                for (c in 0 until channels) {
                    val cOff = c * phrase.tokens
                    val outOff = c * width
                    for (i in 0 until width) {
                        data[outOff + i] = features[cOff + phrase.frames[left + i]]
                    }
                }
                return OnnxTensor.createTensor(
                    env,
                    FloatBuffer.wrap(data),
                    longArrayOf(1, channels.toLong(), width.toLong()),
                )
            }

            val pcm = styleTensor(phrase.style).use { vector ->
                expand(phrase.prosody).use { prosody ->
                    expand(phrase.text).use { text ->
                        decoder.run(
                            mapOf("style" to vector, "prosody" to prosody, "text" to text),
                        ).use { result ->
                            val audio = (result[0] as OnnxTensor).floatBuffer
                            check(audio.remaining() == (right - left) * hop)
                            val from = (pos - left) * hop - if (pos > 0) fade else 0
                            val to = (end - left) * hop - if (end < frames) fade else 0
                            val samples = FloatArray(to - from)
                            audio.position(from)
                            audio.get(samples)
                            phrase.overlap?.let { tail ->
                                for (i in tail.indices) {
                                    val t = i.toFloat() / (tail.size - 1)
                                    samples[i] = tail[i] * (1 - t) + samples[i] * t
                                }
                            }
                            if (end < frames) {
                                phrase.overlap = FloatArray(2 * fade).also { audio.get(it) }
                            }
                            samples
                        }
                    }
                }
            }

            if (phrase.gain == 0f) {
                val peak = pcm.maxOfOrNull { abs(it) } ?: 0f
                phrase.gain = if (peak.isFinite() && peak > 0.0001f) 28000f / peak else 1f
            }
            check(!cancel.get())
            phrase.position = end
            return ShortArray(pcm.size) {
                (pcm[it] * phrase.gain).toInt().coerceIn(-32768, 32767).toShort()
            }
        }

        fun render(phrases: JSONArray, cancel: AtomicBoolean, sink: (ShortArray) -> Unit) {
            for (i in 0 until phrases.length()) {
                check(!cancel.get())
                val symbols = phrases.getJSONObject(i).getJSONArray("symbols")
                val list = List(symbols.length()) { symbols.getString(it) }
                val phrase = encode(list) ?: continue
                while (phrase.position < phrase.frames.size) {
                    sink(decodeWindow(phrase, cancel))
                }
            }
        }

        override fun close() {
            runCatching { decoder.close() }
            runCatching { encoder.close() }
        }
    }

    companion object {
        private const val KEY_SELECTED_VOICE = "selected_nara_voice"
        private const val VOICES_BASE_URL =
            "https://pub-2140f4ecfc92495e9e88bfb91bfff53e.r2.dev/voices-v1/"
        private const val PAGE_URL = "file:///android_asset/nara/android.html"
        private const val SAMPLE_RATE = 24000
        private const val MIN_VOICE_FREE_BYTES = 150L * 1024 * 1024
    }
}
