package com.sakar.sakar

import android.content.res.AssetManager
import android.graphics.Typeface
import android.text.SpannableString
import android.text.Spanned
import android.text.style.MetricAffectingSpan
import android.graphics.Paint
import android.graphics.pdf.PdfDocument
import android.text.StaticLayout
import android.text.TextPaint
import java.io.OutputStream

private class MyanmarFont(private val font: Typeface) : MetricAffectingSpan() {
    override fun updateDrawState(tp: TextPaint) { tp.typeface = font }
    override fun updateMeasureState(tp: TextPaint) { tp.typeface = font }
}

internal fun writeTranscriptPdf(text: String, out: OutputStream, assets: AssetManager) {
    // Use the same metrics for pagination and drawing. Keep the device font
    // fallback chain for Thai, Japanese, Chinese, Latin and emoji.
    val styled = SpannableString(text)
    val font = runCatching {
        Typeface.createFromAsset(assets, "flutter_assets/assets/fonts/NotoSansMyanmar-Regular.ttf")
    }.getOrNull()
    if (font != null) {
        Regex("[\u1000-\u109F\uAA60-\uAA7F\uA9E0-\uA9FF]+").findAll(text).forEach { run ->
            styled.setSpan(MyanmarFont(font), run.range.first, run.range.last + 1,
                Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
        }
    }
    val paint = TextPaint(Paint.ANTI_ALIAS_FLAG).apply { textSize = 13f }
    val layout = StaticLayout.Builder.obtain(styled, 0, styled.length, paint, 515)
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
