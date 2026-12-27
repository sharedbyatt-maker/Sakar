package com.sakar.sakar.offline

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.os.StatFs
import com.google.mlkit.common.model.DownloadConditions
import com.google.mlkit.common.model.RemoteModelManager
import com.google.mlkit.nl.translate.TranslateLanguage
import com.google.mlkit.nl.translate.TranslateRemoteModel
import com.google.mlkit.nl.translate.Translation
import com.google.mlkit.nl.translate.TranslatorOptions
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.suspendCancellableCoroutine
import org.eimg.mboard.translation.Decoder
import org.eimg.mboard.translation.ModelPack
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException

/**
 * Offline 5-language translation engine:
 * - Direct MY <-> EN via MyanmarTranslator-210M-Pro (Apache 2.0, JNI `libmbtranslate.so`).
 * - MY <-> TH / JA / ZH-Hans via English pivot + Google ML Kit On-Device Translate.
 * Owns native resources on a single worker and evicts them after inactivity.
 */
internal class OfflineTranslator(context: Context) {
    private val app = context.applicationContext
    private val main = Handler(Looper.getMainLooper())
    private val worker = Executors.newSingleThreadExecutor()
    private val storageBase = app.noBackupFilesDir ?: app.filesDir
    private val pack = ModelPack(storageBase.resolve("translator"))
    private val modelManager: RemoteModelManager? by lazy {
        runCatching { RemoteModelManager.getInstance() }.getOrNull()
    }

    @Volatile
    private var activeDownload: ModelPack.Work? = null

    private var decoder: Decoder? = null
    private val clients = linkedMapOf<Pair<String,String>, com.google.mlkit.nl.translate.Translator>()
    private val idle = Runnable { trim() }
    private fun release() {
        decoder?.close()
        decoder = null
        clients.values.forEach { it.close() }
        clients.clear()
    }

    fun trim() {
        if (!worker.isShutdown) worker.execute { release() }
    }

    fun close() {
        main.removeCallbacks(idle)
        cancelDownload()
        trim()
        worker.shutdown()
    }

    fun isReady(): Boolean = pack.present()
    fun downloadSizeBytes(): Long = pack.downloadSize

    fun cancelDownload() {
        activeDownload?.cancelled = true
    }

    fun deleteBaseModel(done: (Boolean) -> Unit) {
        cancelDownload()
        worker.execute {
            release()
            val ok = runCatching { pack.remove() }.isSuccess
            main.post { done(ok) }
        }
    }

    fun downloadBaseModel(
        onProgress: (percent: Int, stage: String) -> Unit,
        onDone: (error: String?) -> Unit,
    ) {
        if (activeDownload != null) {
            onDone("Download already in progress")
            return
        }
        storageBase.mkdirs()
        val avail = runCatching { StatFs(storageBase.absolutePath).availableBytes }
            .getOrDefault(Long.MAX_VALUE)
        if (avail < MIN_TRANSLATOR_FREE_BYTES) {
            main.post {
                onDone("ဖုန်းထဲတွင် နေရာလွတ် အနည်းဆုံး 750 MB လိုအပ်ပါသည်။")
            }
            return
        }
        val work = ModelPack.Work(pack.downloadSize) { pct, _ ->
            main.post { onProgress(pct.coerceAtMost(79), "downloading") }
        }
        activeDownload = work
        worker.execute {
            release()
            try {
                try {
                    pack.download(
                        work = work,
                        onStage = { stage, pct -> main.post { onProgress(pct, stage) } },
                    )
                } catch (timeout: java.net.SocketTimeoutException) {
                    work.check()
                    // Use a fresh progress counter when resuming a partial download.
                    val resumed = ModelPack.Work(pack.downloadSize) { pct, _ ->
                        main.post { onProgress(pct.coerceAtMost(79), "downloading") }
                    }
                    activeDownload = resumed
                    work.check()
                    pack.download(
                        work = resumed,
                        onStage = { stage, pct -> main.post { onProgress(pct, stage) } },
                    )
                }
                main.post { onDone(null) }
            } catch (_: java.util.concurrent.CancellationException) {
                main.post { onDone("Cancelled") }
            } catch (e: Throwable) {
                main.post { onDone(e.message ?: "Download failed") }
            } finally {
                activeDownload = null
            }
        }
    }

    private fun toMlKitCode(apiCode: String): String? = when (apiCode) {
        "en" -> TranslateLanguage.ENGLISH
        "th" -> TranslateLanguage.THAI
        "ja" -> TranslateLanguage.JAPANESE
        "zh-Hans", "zh" -> TranslateLanguage.CHINESE
        else -> null
    }

    fun getDownloadedMlKitPacks(onResult: (List<String>) -> Unit) {
        val mgr = modelManager
        if (mgr == null) {
            main.post { onResult(emptyList()) }
            return
        }
        mgr.getDownloadedModels(TranslateRemoteModel::class.java)
            .addOnSuccessListener { models ->
                val reverse = mapOf(
                    TranslateLanguage.THAI to "th",
                    TranslateLanguage.JAPANESE to "ja",
                    TranslateLanguage.CHINESE to "zh-Hans",
                )
                val codes = models.mapNotNull { reverse[it.language] }.sorted()
                main.post { onResult(codes) }
            }
            .addOnFailureListener {
                main.post { onResult(emptyList()) }
            }
    }

    fun downloadMlKitPack(apiCode: String, onDone: (String?) -> Unit) {
        val code = toMlKitCode(apiCode)
        if (code == null) {
            onDone("Unsupported language pack")
            return
        }
        val mgr = modelManager
        if (mgr == null) {
            main.post { onDone("ML Kit unavailable on this device") }
            return
        }
        val conditions = DownloadConditions.Builder().build()
        val targetModel = TranslateRemoteModel.Builder(code).build()
        // Always ensure ENGLISH pivot pack is downloaded alongside TH/JA/ZH for 100% offline MY <-> Foreign.
        val englishModel = TranslateRemoteModel.Builder(TranslateLanguage.ENGLISH).build()
        mgr.download(targetModel, conditions)
            .addOnSuccessListener {
                if (code == TranslateLanguage.ENGLISH) {
                    main.post { onDone(null) }
                } else {
                    mgr.download(englishModel, conditions)
                        .addOnSuccessListener { main.post { onDone(null) } }
                        .addOnFailureListener { e ->
                            main.post { onDone(e.message ?: "English pivot pack download failed") }
                        }
                }
            }
            .addOnFailureListener { e -> main.post { onDone(e.message ?: "Download failed") } }
    }

    fun deleteMlKitPack(apiCode: String, onDone: (Boolean) -> Unit) {
        val code = toMlKitCode(apiCode)
        if (code == null) {
            onDone(false)
            return
        }
        val mgr = modelManager
        if (mgr == null) {
            main.post { onDone(false) }
            return
        }
        val model = TranslateRemoteModel.Builder(code).build()
        trim()
        mgr.deleteDownloadedModel(model)
            .addOnSuccessListener { main.post { onDone(true) } }
            .addOnFailureListener { main.post { onDone(false) } }
    }

    fun translate(
        text: String,
        from: String,
        to: String,
        onDone: (translated: String?, pivot: String?, error: String?) -> Unit,
    ) {
        val cleaned = text.trim()
        if (cleaned.isEmpty()) {
            onDone("", null, null)
            return
        }
        if (from == to) {
            onDone(cleaned, null, null)
            return
        }
        val needsDecoder = from == "my" || to == "my"
        if (needsDecoder && !pack.present()) {
            onDone(null, null, "Offline translation model not installed")
            return
        }
        main.removeCallbacks(idle)
        worker.execute {
            try {
                var pivot: String? = null
                val result = when {
                    from == "my" && to == "en" -> runDecoderChunked(cleaned, toBurmese = false)
                    from == "en" && to == "my" -> runDecoderChunked(cleaned, toBurmese = true)
                    from == "my" -> {
                        val english = runDecoderChunked(cleaned, toBurmese = false)
                        check(english.isNotBlank()) { "Empty pivot" }
                        pivot = english
                        runMlKit(english, "en", to)
                    }
                    to == "my" -> {
                        val english = runMlKit(cleaned, from, "en")
                        check(english.isNotBlank()) { "Empty pivot" }
                        pivot = english
                        runDecoderChunked(english, toBurmese = true)
                    }
                    else -> runMlKit(cleaned, from, to)
                }
                main.post { onDone(result.trim(), pivot, null) }
            } catch (e: Throwable) {
                release()
                main.post { onDone(null, null, e.message ?: "Offline translation failed") }
            } finally {
                main.removeCallbacks(idle)
                if (!worker.isShutdown) main.postDelayed(idle, 20_000L)
            }
        }
    }

    private fun runDecoderChunked(text: String, toBurmese: Boolean): String {
        val active = decoder ?: Decoder(pack.folder, AtomicBoolean(false)).also { decoder = it }
        return active.let { decoder ->
            val lines = text.split("\n")
            lines.joinToString("\n") { line ->
                val trimmed = line.trim()
                if (trimmed.isEmpty()) return@joinToString ""
                val chunks = splitChunks(trimmed, decoder, maxTokens = 120)
                chunks.joinToString(if (toBurmese) " " else " ") { chunk ->
                    decoder.infer(chunk, toBurmese).trim()
                }
            }
        }
    }

    private fun splitChunks(text: String, decoder: Decoder, maxTokens: Int): List<String> {
        if (decoder.tokens(text) <= maxTokens) return listOf(text)
        val sentenceRegex = Regex("(?<=[။.!?。！？])\\s*")
        val parts = text.split(sentenceRegex).filter { it.isNotBlank() }
        // Split even a single sentence at character boundaries, never inside a surrogate pair.
        val bounded = parts.flatMap { part ->
            val out = mutableListOf<String>()
            var rest = part
            while (decoder.tokens(rest) > maxTokens) {
                val breaks = java.text.BreakIterator.getCharacterInstance(java.util.Locale.ROOT)
                breaks.setText(rest)
                var last = 0
                var space = 0
                var pos = breaks.next()
                while (pos != java.text.BreakIterator.DONE &&
                    decoder.tokens(rest.substring(0, pos)) <= maxTokens) {
                    last = pos
                    if (rest[pos-1].isWhitespace()) space = pos
                    pos = breaks.next()
                }
                check(last > 0) { "Unsegmentable text" }
                val cut = if (space > last / 2) space else last
                out.add(rest.substring(0, cut))
                rest = rest.substring(cut)
            }
            if (rest.isNotBlank()) out.add(rest)
            out
        }

        val chunks = mutableListOf<String>()
        val buf = StringBuilder()
        for (part in bounded) {
            val candidate = if (buf.isEmpty()) part else "$buf $part"
            if (decoder.tokens(candidate) <= maxTokens) {
                buf.clear()
                buf.append(candidate)
            } else {
                if (buf.isNotEmpty()) chunks.add(buf.toString())
                buf.clear()
                buf.append(part)
            }
        }
        if (buf.isNotEmpty()) chunks.add(buf.toString())
        return chunks
    }

    private suspend fun isMlKitModelDownloaded(langCode: String): Boolean {
        val mgr = modelManager ?: return false
        val model = TranslateRemoteModel.Builder(langCode).build()
        return suspendCancellableCoroutine { cont ->
            mgr.isModelDownloaded(model)
                .addOnSuccessListener { ok -> if (cont.isActive) cont.resume(ok) }
                .addOnFailureListener { if (cont.isActive) cont.resume(false) }
        }
    }

    private fun runMlKit(text: String, from: String, to: String): String =
        runBlocking(Dispatchers.IO) {
            val src = toMlKitCode(from) ?: error("Unsupported source language: $from")
            val dst = toMlKitCode(to) ?: error("Unsupported target language: $to")
            if (!isMlKitModelDownloaded(src) || !isMlKitModelDownloaded(dst)) {
                error("Offline ဘာသာစကား Pack မဒေါင်းရသေးပါ — ဆက်တင်ထဲတွင် ဒေါင်းလုဒ်လုပ်ပါ။")
            }
            val translator = clients.getOrPut(src to dst) {
                if (clients.size >= 2) clients.remove(clients.keys.first())?.close()
                Translation.getClient(TranslatorOptions.Builder()
                    .setSourceLanguage(src).setTargetLanguage(dst).build())
            }
            kotlinx.coroutines.withTimeout(15_000L) {
                suspendCancellableCoroutine<String> { cont ->
                    translator.translate(text)
                        .addOnSuccessListener { out -> if (cont.isActive) cont.resume(out) }
                        .addOnFailureListener { e ->
                            if (cont.isActive) cont.resumeWithException(e)
                        }
                }
            }
        }

    companion object {
        private const val MIN_TRANSLATOR_FREE_BYTES = 750L * 1024 * 1024
    }
}
