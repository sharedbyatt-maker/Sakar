package com.sakar.sakar

import android.graphics.Paint
import android.graphics.pdf.PdfDocument
import android.text.StaticLayout
import android.text.TextPaint
import java.io.OutputStream

internal fun writeTranscriptPdf(text: String, out: OutputStream) {
    val paint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply { textSize = 13f }
    val layout = StaticLayout.Builder.obtain(text, 0, text.length, paint, 515)
        .setLineSpacing(4f, 1f).build()
    val pdf = PdfDocument()
    try {
        var first = 0
        var pageNumber = 1
        while (first < layout.lineCount) {
            val top = layout.getLineTop(first)
            var next = first + 1
            while (next < layout.lineCount && layout.getLineBottom(next) - top <= 760) next++
            val page = pdf.startPage(PdfDocument.PageInfo.Builder(595, 842, pageNumber++).create())
            try {
                page.canvas.translate(40f, 40f - top)
                page.canvas.clipRect(0, top, 515, layout.getLineBottom(next - 1))
                layout.draw(page.canvas)
            } finally {
                pdf.finishPage(page)
            }
            first = next
        }
        pdf.writeTo(out)
    } finally {
        pdf.close()
    }
}
