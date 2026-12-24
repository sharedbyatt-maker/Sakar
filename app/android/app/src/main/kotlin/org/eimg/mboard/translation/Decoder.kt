package org.eimg.mboard.translation

import java.io.File
import java.util.concurrent.CancellationException
import java.util.concurrent.atomic.AtomicBoolean

/**
 * JNI bridge to libmbtranslate.so (MyanmarTranslator-210M-Pro + SentencePiece).
 * Package name MUST remain `org.eimg.mboard.translation` to match JNI symbols.
 */
internal class Decoder(folder: File, private val cancelled: AtomicBoolean) : AutoCloseable {
    private external fun create(folder: ByteArray): Long
    private external fun tokens(handle: Long, input: ByteArray): Int
    private external fun generate(
        handle: Long,
        input: ByteArray,
        my: Boolean,
        stop: AtomicBoolean,
    ): ByteArray?
    private external fun release(handle: Long)

    private var handle: Long

    init {
        System.loadLibrary("mbtranslate")
        handle = create(folder.absolutePath.toByteArray())
        check(handle != 0L) { "Failed to initialize offline translator decoder" }
    }

    fun tokens(input: String): Int {
        check(handle != 0L)
        return tokens(handle, input.toByteArray()).also { check(it >= 0) }
    }

    fun infer(input: String, toBurmese: Boolean): String {
        check(handle != 0L)
        val bytes = generate(handle, input.toByteArray(), toBurmese, cancelled)
        if (cancelled.get()) throw CancellationException()
        check(bytes != null) { "Offline translator returned null" }
        return bytes.decodeToString(throwOnInvalidSequence = true)
    }

    override fun close() {
        if (handle != 0L) {
            release(handle)
            handle = 0L
        }
    }
}
