package com.blockydad.highscoreapp

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.BlurMaskFilter
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RadialGradient
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.text.TextUtils
import android.text.TextPaint

/** Draws one High Score Marquee page: box art and a personal best on CRT glass. */
class MarqueeRenderer(context: Context) {
    data class Entry(
        val system: String,
        val systemName: String,
        val name: String,
        val score: String,
        val date: String,
        val art: String?,
    )

    // Page size in pixels; layout values below are in the mockup's units
    // (a 372 x 194 widget), scaled by [u].
    private val w = 640
    private val h = 334
    private val u = w / 372f

    private val blue = Color.parseColor("#7FE3FF")
    private val righteous: Typeface = font(context, "Righteous-Regular.ttf")
    private val eightBit: Typeface = font(context, "EightBitAtari-Regular.ttf")

    private fun font(context: Context, file: String): Typeface = try {
        Typeface.createFromAsset(context.assets, "flutter_assets/assets/fonts/$file")
    } catch (e: Exception) {
        Typeface.DEFAULT_BOLD
    }

    fun render(e: Entry, index: Int, count: Int): Bitmap {
        val (bitmap, canvas) = glass()
        val pad = 16 * u
        val artH = 164 * u
        val top = (h - artH) / 2
        val art = e.art?.let { decode(it, artH.toInt()) }
        val artW = art?.let { artH * it.width / it.height } ?: (artH * 0.72f)
        val artRect = RectF(pad, top, pad + artW, top + artH)
        val x = artRect.right + 14 * u
        val right = w - 14 * u
        var y = top + 2 * u
        y = text(canvas, e.systemName, x, y, 8f, eightBit, Color.parseColor("#9FB3C2"), right - 44 * u, 0.12f)
        y = text(canvas, e.name, x, y + 5 * u, 19f, righteous, Color.WHITE, right - x, 0f)
        y = text(canvas, "HIGH SCORE", x, y + 16 * u, 8f, eightBit, Color.parseColor("#9FB3C2"), right - x, 0.12f)
        y = glowText(canvas, e.score, x, y + 2 * u, 38f, right - x)
        text(canvas, e.date, x, y + 8 * u, 7f, eightBit, Color.parseColor("#6F8796"), right - x, 0.1f)

        joystick(canvas, w - 14 * u - 17 * u, 12 * u + 11 * u, 34 * u)
        dots(canvas, index, count)
        finish(canvas)
        // The box art goes on last, over the scanlines and glare: the glass
        // look covers the whole widget except the art itself.
        if (art != null) {
            canvas.save()
            canvas.clipPath(Path().apply { addRoundRect(artRect, 8 * u, 8 * u, Path.Direction.CW) })
            canvas.drawBitmap(art, null, artRect, Paint(Paint.FILTER_BITMAP_FLAG))
            canvas.restore()
            art.recycle()
        } else {
            val p = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.parseColor("#12222C") }
            canvas.drawRoundRect(artRect, 8 * u, 8 * u, p)
            joystick(canvas, artRect.centerX(), artRect.centerY(), artW * 0.6f)
        }

        return bitmap
    }

    fun renderEmpty(): Bitmap {
        val (bitmap, canvas) = glass()
        joystick(canvas, w / 2f, h * 0.36f, 90 * u)
        val title = "NO SCORES YET"
        val p = paint(9f, eightBit, blue, 0.15f)
        canvas.drawText(title, (w - p.measureText(title)) / 2, h * 0.66f, glowPaint(p, 6 * u))
        canvas.drawText(title, (w - p.measureText(title)) / 2, h * 0.66f, p)
        val sub = "Log a high score to light up the marquee"
        val s = paint(13f, righteous, Color.parseColor("#CFD8E3"), 0f)
        canvas.drawText(sub, (w - s.measureText(sub)) / 2, h * 0.80f, s)
        finish(canvas)
        return bitmap
    }

    private fun glass(): Pair<Bitmap, Canvas> {
        val bitmap = Bitmap.createBitmap(w, h, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val clip = Path().apply { addRoundRect(RectF(0f, 0f, w.toFloat(), h.toFloat()), 22 * u, 22 * u, Path.Direction.CW) }
        canvas.clipPath(clip)
        val g = Paint().apply {
            shader = RadialGradient(
                w / 2f, h * 0.45f, w * 0.62f,
                intArrayOf(Color.parseColor("#0E1F2B"), Color.parseColor("#071019"), Color.parseColor("#020507")),
                floatArrayOf(0f, 0.6f, 1f), Shader.TileMode.CLAMP,
            )
        }
        canvas.drawRect(0f, 0f, w.toFloat(), h.toFloat(), g)
        return bitmap to canvas
    }

    /** Scanlines, glare and the faint rim over everything, like CRT glass. */
    private fun finish(canvas: Canvas) {
        val lines = Paint().apply { color = Color.argb(90, 0, 0, 0) }
        var y = 0f
        while (y < h) {
            canvas.drawRect(0f, y, w.toFloat(), y + 1.5f * u * 0.6f, lines)
            y += 4 * u * 0.6f
        }
        val glare = Paint().apply {
            shader = RadialGradient(
                w * 0.25f, h * 0.15f, w * 0.45f,
                Color.argb(26, 255, 255, 255), Color.argb(0, 255, 255, 255), Shader.TileMode.CLAMP,
            )
        }
        canvas.drawRect(0f, 0f, w.toFloat(), h.toFloat(), glare)
        val rim = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 1.5f
            color = Color.argb(26, 127, 227, 255)
        }
        canvas.drawRoundRect(RectF(0.75f, 0.75f, w - 0.75f, h - 0.75f), 22 * u, 22 * u, rim)
    }

    private fun paint(size: Float, face: Typeface, color: Int, spacing: Float) =
        TextPaint(Paint.ANTI_ALIAS_FLAG).apply {
            typeface = face
            textSize = size * u
            this.color = color
            letterSpacing = spacing
        }

    private fun glowPaint(base: TextPaint, radius: Float) = TextPaint(base).apply {
        maskFilter = BlurMaskFilter(radius, BlurMaskFilter.Blur.NORMAL)
    }

    /** Draws [s] with its top at [top]; returns the bottom of the line. */
    private fun text(
        canvas: Canvas, s: String, x: Float, top: Float, size: Float,
        face: Typeface, color: Int, maxWidth: Float, spacing: Float,
    ): Float {
        val p = paint(size, face, color, spacing)
        val fit = TextUtils.ellipsize(s, p, maxWidth, TextUtils.TruncateAt.END).toString()
        val m = p.fontMetrics
        canvas.drawText(fit, x, top - m.ascent, p)
        return top - m.ascent + m.descent
    }

    private fun glowText(canvas: Canvas, s: String, x: Float, top: Float, size: Float, maxWidth: Float): Float {
        var p = paint(size, righteous, blue, 0f)
        while (p.measureText(s) > maxWidth && p.textSize > 12 * u) p.textSize -= u
        val base = top - p.fontMetrics.ascent
        canvas.drawText(s, x, base, glowPaint(p, 14 * u).apply { alpha = 150 })
        canvas.drawText(s, x, base, glowPaint(p, 5 * u).apply { alpha = 220 })
        canvas.drawText(s, x, base, p)
        return base + p.fontMetrics.descent
    }

    private fun joystick(canvas: Canvas, cx: Float, cy: Float, width: Float) {
        val path = Widgets.joystickPath()
        val b = RectF()
        path.computeBounds(b, true)
        val k = width / b.width()
        canvas.save()
        canvas.translate(cx - b.centerX() * k, cy - b.centerY() * k)
        canvas.scale(k, k)
        val stroke = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            style = Paint.Style.STROKE
            strokeWidth = 10f
            strokeJoin = Paint.Join.ROUND
            strokeCap = Paint.Cap.ROUND
            color = blue
        }
        canvas.drawPath(path, Paint(stroke).apply { maskFilter = BlurMaskFilter(8f, BlurMaskFilter.Blur.NORMAL) })
        canvas.drawPath(path, stroke)
        canvas.restore()
    }

    private fun dots(canvas: Canvas, index: Int, count: Int) {
        if (count < 2) return
        val r = 3 * u
        val gap = 12 * u
        var cx = w - 16 * u - r - (count - 1) * gap
        val cy = h - 12 * u - r
        val off = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = Color.parseColor("#2A4452") }
        val on = Paint(Paint.ANTI_ALIAS_FLAG).apply { color = blue }
        for (i in 0 until count) {
            if (i == index) {
                canvas.drawCircle(cx, cy, r * 2, Paint(on).apply { maskFilter = BlurMaskFilter(4 * u, BlurMaskFilter.Blur.NORMAL); alpha = 160 })
            }
            canvas.drawCircle(cx, cy, r, if (i == index) on else off)
            cx += gap
        }
    }

    /** Decodes box art at about [height] pixels tall. */
    private fun decode(path: String, height: Int): Bitmap? = try {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(path, bounds)
        var sample = 1
        while (bounds.outHeight / (sample * 2) >= height) sample *= 2
        BitmapFactory.decodeFile(path, BitmapFactory.Options().apply { inSampleSize = sample })
    } catch (e: Exception) {
        null
    }
}
