package org.eimg.mboard.translation

import java.io.File
import java.io.FileOutputStream
import java.io.IOException
import java.net.HttpURLConnection
import java.net.URL

/**
 * Adapted from MBoard (MIT License).
 * Resumable HTTP downloader for pinned public model artifacts.
 */
internal class ModelTransfer(
    private val open: (String) -> HttpURLConnection = {
        URL(it).openConnection() as HttpURLConnection
    },
) {
    class InvalidModel : IOException("Invalid model checksum")

    fun fetch(
        part: ModelPack.Part,
        file: File,
        work: ModelPack.Work,
        base: String = ModelPack.URL,
    ) {
        work.check()
        val offset = file.length()
        if (offset == part.bytes) {
            work.advance(offset.toInt())
            return
        }
        val connection = open(base + part.name)
        try {
            connection.instanceFollowRedirects = true
            connection.connectTimeout = 20_000
            connection.readTimeout = 30_000
            connection.useCaches = false
            connection.setRequestProperty("Accept-Encoding", "identity")
            if (offset > 0) connection.setRequestProperty("Range", "bytes=$offset-")
            val start = when (connection.responseCode) {
                200 -> 0L
                206 -> {
                    val expected = "bytes $offset-${part.bytes - 1}/${part.bytes}"
                    if (connection.getHeaderField("Content-Range") != expected) {
                        throw IOException("Unexpected Content-Range")
                    }
                    offset
                }
                416 -> {
                    file.delete()
                    throw IOException("Range not satisfiable")
                }
                else -> throw IOException("HTTP ${connection.responseCode}")
            }
            val length = connection.contentLengthLong
            if (length >= 0 && length != part.bytes - start) {
                throw IOException("Unexpected content length")
            }
            work.check()
            connection.inputStream.use { input ->
                FileOutputStream(file, start > 0).use { out ->
                    if (out.channel.size() != start) throw IOException("File offset mismatch")
                    work.advance(start.toInt())
                    var written = start
                    val buffer = ByteArray(128 * 1024)
                    while (true) {
                        work.check()
                        val count = input.read(buffer)
                        if (count < 0) break
                        work.check()
                        if (count == 0 || written + count > part.bytes) {
                            throw IOException("Corrupt stream length")
                        }
                        out.write(buffer, 0, count)
                        written += count
                        work.advance(count)
                    }
                    out.fd.sync()
                    if (written != part.bytes) throw IOException("Incomplete download")
                }
            }
        } finally {
            connection.disconnect()
        }
    }
}
