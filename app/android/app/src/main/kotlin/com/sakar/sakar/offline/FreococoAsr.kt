package com.sakar.sakar.offline

import ai.onnxruntime.OnnxTensor
import ai.onnxruntime.OrtEnvironment
import ai.onnxruntime.OrtLoggingLevel
import ai.onnxruntime.OrtSession
import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Handler
import android.os.Looper
import android.os.SystemClock
import org.json.JSONObject
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.FloatBuffer
import java.nio.LongBuffer
import java.nio.channels.FileChannel
import java.util.concurrent.Executors
import java.util.concurrent.ScheduledFuture
import java.util.concurrent.ScheduledThreadPoolExecutor
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.sqrt

/**
 * Offline Burmese Speech-to-Text Engine powered by Freococo Myanmar ASR (Apache 2.0)
 * + Silero VAD (MIT) via ONNX Runtime. Adapted from MBoard (MIT License).
 *
 * Works without Google Speech Services or internet (including LDPlayer & China ROM phones).
 * Releases ONNX sessions immediately after each utterance to keep RAM usage minimal.
 */
internal class FreococoAsr(context: Context) {
    private val app = context.applicationContext
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private val previewExecutor = Executors.newSingleThreadExecutor()
    private val idleScheduler = ScheduledThreadPoolExecutor(1) { r ->
        Thread(r, "sakar-asr-idle").apply { isDaemon = true }
    }
    private val running = AtomicBoolean(false)
    private val previewBusy = AtomicBoolean(false)
    private val decodeLock = Any()
    private val sessionLock = Any()

    private var cachedVocab: List<String>? = null
    private var cachedAsr: OrtSession? = null
    private var cachedVad: OrtSession? = null
    private var idleFuture: ScheduledFuture<*>? = null

    @Volatile
    private var finishRequested = false

    @Volatile
    private var cancelled = false

    @Volatile
    private var activeRunOpts: OrtSession.RunOptions? = null

    fun isAvailable(): Boolean = try {
        val list = app.assets.list("speech")?.toSet() ?: emptySet()
        list.contains("speech.ort") &&
            list.contains("silero_vad_16k_op15.onnx") &&
            list.contains("vocab.json")
    } catch (_: Exception) {
        false
    }

    fun hasMicPermission(): Boolean =
        app.checkSelfPermission(Manifest.permission.RECORD_AUDIO) == PackageManager.PERMISSION_GRANTED

    fun stop() {
        finishRequested = true
    }

    fun cancel() {
        cancelled = true
        finishRequested = true
        runCatching { activeRunOpts?.setTerminate(true) }
    }

    fun start(
        pauseMs: Int,
        onSpeech: () -> Unit,
        onPartial: (String) -> Unit,
        onFinal: (String) -> Unit,
        onError: (String) -> Unit,
    ) {
        if (!hasMicPermission()) {
            main.post { onError("မိုက်ခရိုဖုန်း အသုံးပြုခွင့် ပေးပါ။") }
            return
        }
        if (!isAvailable()) {
            main.post { onError("Offline မြန်မာ ASR ဖိုင်များ မရှိပါ။") }
            return
        }
        if (!running.compareAndSet(false, true)) {
            main.post { onError("မိုက်ခရိုဖုန်း အသုံးပြုနေပါသည်။") }
            return
        }
        finishRequested = false
        cancelled = false

        worker.execute {
            var finalResult: String? = null
            var errorMsg: String? = null
            try {
                finalResult = captureAndDecode(
                    pauseMs = pauseMs,
                    onSpeech = { if (!cancelled) main.post { onSpeech() } },
                    onPartial = { text ->
                        if (!cancelled) main.post { onPartial(text) }
                    },
                )
            } catch (_: SecurityException) {
                errorMsg = "မိုက်ခရိုဖုန်း အသုံးပြုခွင့် ပေးပါ။"
            } catch (_: Throwable) {
                errorMsg = "အသံကို စာအဖြစ် ပြောင်း၍ မရပါ — ပြန်စမ်းပါ။"
            } finally {
                activeRunOpts = null
                running.set(false)
            }
            // Emit final/error only AFTER running is false so an immediate next start() never races.
            if (!cancelled) {
                val err = errorMsg
                val out = finalResult
                if (err != null) {
                    main.post { onError(err) }
                } else if (out != null) {
                    main.post { onFinal(out) }
                }
            }
        }
    }

    @SuppressLint("MissingPermission")
    private fun openMic(): AudioRecord {
        val channel = AudioFormat.CHANNEL_IN_MONO
        val encoding = AudioFormat.ENCODING_PCM_16BIT
        for (rate in listOf(TARGET_HZ, 3 * TARGET_HZ)) {
            val minSize = AudioRecord.getMinBufferSize(rate, channel, encoding)
            if (minSize <= 0) continue
            val rec = try {
                AudioRecord(
                    MediaRecorder.AudioSource.VOICE_RECOGNITION,
                    rate,
                    channel,
                    encoding,
                    maxOf(minSize * 2, rate / 4),
                )
            } catch (_: IllegalArgumentException) {
                continue
            }
            if (rec.state == AudioRecord.STATE_INITIALIZED) return rec
            rec.release()
        }
        error("No supported microphone sample rate")
    }

    private fun acquireSessions(
        env: OrtEnvironment,
    ): Triple<List<String>, OrtSession, OrtSession?> = synchronized(sessionLock) {
        val vocab = cachedVocab ?: loadVocab().also { cachedVocab = it }
        val asr = cachedAsr ?: openAsr(env).also { cachedAsr = it }
        val vad = cachedVad ?: openVad(env)?.also { cachedVad = it }
        Triple(vocab, asr, vad)
    }

    private fun cancelIdleRelease() {
        idleFuture?.cancel(false)
        idleFuture = null
    }

    private fun scheduleIdleRelease() {
        cancelIdleRelease()
        idleFuture = idleScheduler.schedule(
            { releaseSessions(force = false) },
            30,
            TimeUnit.SECONDS,
        )
    }

    private fun releaseSessions(force: Boolean = false) = synchronized(decodeLock) {
        if (!force && running.get()) return@synchronized
        synchronized(sessionLock) {
            if (!force && running.get()) return@synchronized
            runCatching { cachedVad?.close() }
            runCatching { cachedAsr?.close() }
            cachedVad = null
            cachedAsr = null
        }
    }

    fun close() {
        cancel()
        cancelIdleRelease()
        previewExecutor.execute {
            releaseSessions(force = true)
        }
    }

    private fun captureAndDecode(
        pauseMs: Int,
        onSpeech: () -> Unit,
        onPartial: (String) -> Unit,
    ): String? {
        cancelIdleRelease()
        val env = OrtEnvironment.getEnvironment(OrtLoggingLevel.ORT_LOGGING_LEVEL_FATAL, "Sakar")
        val (vocab, asrSession, vadSession) = acquireSessions(env)
        var mic: AudioRecord? = null

        try {
            mic = openMic()
            val rate = mic.sampleRate
            val stride = rate / TARGET_HZ
            val maxSamples = rate * MAX_SECONDS
            val pcm = ShortArray(maxSamples)
            val pauses = mutableListOf<Int>()
            var lastPause = 0
            var readErrors = 0
            var count = 0
            var analyzed = 0
            var voicedSamples = 0
            var lastVoiceSample = 0
            var activeRun = 0
            var noiseFloor = -1.0
            var vadHealthy = vadSession != null

            val vadContext = 64
            val vadBlock = 512
            val vadInput = ByteBuffer.allocateDirect((vadContext + vadBlock) * 4)
                .order(ByteOrder.nativeOrder()).asFloatBuffer()
            val vadState = ByteBuffer.allocateDirect(2 * 128 * 4)
                .order(ByteOrder.nativeOrder()).asFloatBuffer()
            val vadRate = LongBuffer.wrap(longArrayOf(TARGET_HZ.toLong()))

            fun vadProb(offset: Int): Float {
                val session = vadSession ?: return -1f
                vadInput.position(vadContext)
                for (i in 0 until vadBlock) {
                    vadInput.put(mono16k(pcm, offset + i * stride, stride))
                }
                vadInput.rewind()
                OnnxTensor.createTensor(env, vadInput, longArrayOf(1, vadInput.capacity().toLong()))
                    .use { audio ->
                        OnnxTensor.createTensor(env, vadState, longArrayOf(2, 1, 128))
                            .use { history ->
                                OnnxTensor.createTensor(env, vadRate, longArrayOf())
                                    .use { hz ->
                                        session.run(
                                            mapOf("input" to audio, "state" to history, "sr" to hz),
                                        ).use { out ->
                                            val prob = (out[0] as OnnxTensor).floatBuffer.get(0)
                                            vadState.clear()
                                            vadState.put((out[1] as OnnxTensor).floatBuffer)
                                            vadState.rewind()
                                            for (i in 0 until vadContext) {
                                                vadInput.put(i, vadInput.get(vadBlock + i))
                                            }
                                            return prob
                                        }
                                    }
                            }
                    }
            }

            fun energyActive(offset: Int, frame: Int): Boolean {
                var power = 0.0
                for (i in offset until offset + frame) {
                    val s = pcm[i].toDouble()
                    power += s * s
                }
                val rms = sqrt(power / frame)
                val floor = minOf(rms, 600.0)
                noiseFloor = if (noiseFloor < 0) floor else noiseFloor + (floor - noiseFloor) * 0.18
                return rms > maxOf(0.006 * 32768, noiseFloor * 2)
            }

            val scratch = ShortArray(rate / 40)
            mic.startRecording()
            check(mic.recordingState == AudioRecord.RECORDSTATE_RECORDING)
            val startMs = SystemClock.elapsedRealtime()
            var lastPreviewMs = startMs

            while (!finishRequested && !cancelled && count < maxSamples) {
                val n = mic.read(scratch, 0, minOf(scratch.size, maxSamples - count))
                if (n <= 0) {
                    check(++readErrors < 30) { "Audio capture interrupted" }
                    Thread.sleep(10)
                    continue
                }
                readErrors = 0
                scratch.copyInto(pcm, count, 0, n)
                count += n

                while (true) {
                    val frame = if (vadHealthy) vadBlock * stride else rate / 100
                    if (count - analyzed < frame) break
                    val active = if (vadHealthy) {
                        val score = try {
                            vadProb(analyzed)
                        } catch (_: Exception) {
                            vadHealthy = false
                            activeRun = 0
                            continue
                        }
                        score >= if (activeRun == 0) 0.5f else 0.35f
                    } else {
                        energyActive(analyzed, frame)
                    }
                    analyzed += frame
                    activeRun = if (active) activeRun + frame else 0
                    val confirm = if (vadHealthy) 2 * frame else rate / 25
                    if (activeRun >= confirm) {
                        if (voicedSamples == 0) onSpeech()
                        voicedSamples += if (activeRun == confirm) activeRun else frame
                        lastVoiceSample = analyzed
                    }
                }

                // Keep the same AudioRecord open across decoder windows.
                val hasSpeech = voicedSamples >= rate * 15 / 100
                val quiet = analyzed - lastVoiceSample
                if (hasSpeech && quiet >= rate / 5 && lastPause != lastVoiceSample) {
                    pauses.add(lastVoiceSample + rate / 10)
                    lastPause = lastVoiceSample
                }
                val endMs = if (voicedSamples < rate) pauseMs - 500 else pauseMs
                if (hasSpeech && quiet.toLong() * 1000 >= rate.toLong() * endMs) break
                // Safety timeout if user stays silent for 8 s.
                val now = SystemClock.elapsedRealtime()
                if (!hasSpeech && now - startMs > 8_000L) {
                    break
                }
                // Emit lightweight partial preview asynchronously so mic.read() never overruns.
                if (hasSpeech &&
                    count <= rate * 18 && quiet < rate &&
                    now - lastPreviewMs >= (if (lastPreviewMs == startMs) 800L else 2_200L) &&
                    count >= rate * 7 / 10 &&
                    previewBusy.compareAndSet(false, true)
                ) {
                    lastPreviewMs = now
                    val snapshot = pcm.copyOf(count)
                    previewExecutor.execute {
                        try {
                            if (!cancelled && !finishRequested) {
                                val partial = runCatching {
                                    synchronized(decodeLock) {
                                        decodePcm(env, asrSession, vocab, snapshot, snapshot.size, stride)
                                    }
                                }.getOrNull()
                                if (!partial.isNullOrBlank() && !cancelled && !finishRequested) {
                                    onPartial(partial)
                                }
                            }
                        } finally {
                            previewBusy.set(false)
                        }
                    }
                }
            }

            runCatching { mic.stop() }
            if (cancelled) return null

            val minSamples = (rate * 45) / 100
            if (count < minSamples || voicedSamples < rate * 15 / 100) {
                return ""
            }
            return synchronized(decodeLock) {
                val end = minOf(count, lastVoiceSample + rate / 2)
                val output = mutableListOf<String>()
                var offset = 0
                while (offset < end && !cancelled) {
                    val limit = minOf(end, offset + 18 * rate)
                    val cut = if (limit == end) end else {
                        pauses.lastOrNull { it in (offset + 10 * rate)..limit }
                            ?: minOf(limit, end - rate)
                    }
                    val audio = pcm.copyOfRange(offset, cut)
                    val segment = decodePcm(env, asrSession, vocab, audio, audio.size, stride)
                    if (segment.isNotBlank()) output.add(segment.trim())
                    offset = cut
                }
                output.joinToString(" ")
            }
        } finally {
            runCatching { mic?.release() }
            scheduleIdleRelease()
        }
    }

    private fun decodePcm(
        env: OrtEnvironment,
        session: OrtSession,
        vocab: List<String>,
        pcm: ShortArray,
        count: Int,
        stride: Int,
    ): String {
        val outLen = count / stride
        if (outLen < 7200) return ""
        val audioBuf = ByteBuffer.allocateDirect(outLen * 4)
            .order(ByteOrder.nativeOrder()).asFloatBuffer()
        for (i in 0 until outLen) {
            audioBuf.put(mono16k(pcm, i * stride, stride))
        }
        audioBuf.rewind()
        OnnxTensor.createTensor(env, audioBuf, longArrayOf(1, outLen.toLong())).use { input ->
            OrtSession.RunOptions().use { opts ->
                activeRunOpts = opts
                try {
                    session.run(mapOf("audio" to input), setOf("ids"), opts).use { results ->
                        val frames = (results[0] as OnnxTensor).longBuffer
                        var previous = -1
                        return buildString {
                            while (frames.hasRemaining()) {
                                val id = frames.get().toInt()
                                if (id in vocab.indices && id != previous && id != 0) {
                                    append(if (id == 1) "" else vocab[id])
                                }
                                previous = id
                            }
                        }.trim()
                    }
                } finally {
                    activeRunOpts = null
                }
            }
        }
    }

    private fun mono16k(pcm: ShortArray, offset: Int, stride: Int): Float {
        if (stride <= 1) return pcm[offset] / 32768f
        var sum = 0
        for (i in 0 until stride) sum += pcm[offset + i].toInt()
        return (sum / stride.toFloat()) / 32768f
    }

    private fun loadVocab(): List<String> =
        app.assets.open("speech/vocab.json").bufferedReader().use { reader ->
            val obj = JSONObject(reader.readText())
            val list = MutableList(obj.length()) { "" }
            for (k in obj.keys()) {
                val idx = obj.getInt(k)
                if (idx in list.indices) list[idx] = k
            }
            list
        }

    private fun openAsr(env: OrtEnvironment): OrtSession =
        OrtSession.SessionOptions().use { opts ->
            val mapped = app.assets.openFd("speech/speech.ort").use { fd ->
                fd.createInputStream().use { stream ->
                    stream.channel.map(FileChannel.MapMode.READ_ONLY, fd.startOffset, fd.length)
                }
            }
            opts.setOptimizationLevel(OrtSession.SessionOptions.OptLevel.NO_OPT)
            opts.setSessionLogLevel(OrtLoggingLevel.ORT_LOGGING_LEVEL_FATAL)
            opts.setIntraOpNumThreads(2)
            opts.setInterOpNumThreads(1)
            opts.setCPUArenaAllocator(false)
            opts.setMemoryPatternOptimization(false)
            opts.addConfigEntry("session.load_model_format", "ORT")
            opts.addConfigEntry("session.intra_op.allow_spinning", "0")
            env.createSession(mapped, opts)
        }

    private fun openVad(env: OrtEnvironment): OrtSession? = runCatching {
        val bytes = app.assets.open("speech/silero_vad_16k_op15.onnx").use { it.readBytes() }
        OrtSession.SessionOptions().use { opts ->
            opts.setIntraOpNumThreads(1)
            opts.setInterOpNumThreads(1)
            opts.setCPUArenaAllocator(false)
            opts.setMemoryPatternOptimization(false)
            opts.setSessionLogLevel(OrtLoggingLevel.ORT_LOGGING_LEVEL_FATAL)
            opts.addConfigEntry("session.intra_op.allow_spinning", "0")
            env.createSession(bytes, opts)
        }
    }.getOrNull()

    companion object {
        private const val TARGET_HZ = 16000
        private const val MAX_SECONDS = 90
    }
}
