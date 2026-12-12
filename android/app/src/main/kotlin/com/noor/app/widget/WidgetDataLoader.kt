package com.noor.app.widget

import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.PorterDuff
import android.graphics.PorterDuffXfermode
import android.graphics.Rect
import android.graphics.RectF
import android.graphics.Shader
import java.io.File

data class NoorWidgetData(
    val bitmap: Bitmap?,
    val backgroundCardBitmap: Bitmap,
    val caption: String,
    val senderName: String,
    val timeAgo: String,
    val hasMoment: Boolean,
    val isTextOnly: Boolean,
    val theme: WidgetThemeColors,
)

object WidgetDataLoader {
    private const val PREFS_NAME = "HomeWidgetPreferences"
    private const val KEY_IMAGE_PATH = "noor_latest_image_path"
    private const val KEY_CAPTION = "noor_latest_caption"
    private const val KEY_SENDER_NAME = "noor_latest_sender_name"
    private const val KEY_TIMESTAMP_MS = "noor_latest_timestamp_ms"
    private const val KEY_THEME_ID = "noor_theme_id"
    private const val KEY_HAS_MOMENT = "noor_has_moment"
    private const val KEY_IS_TEXT_ONLY = "noor_latest_is_text"

    fun load(context: Context, isMedium: Boolean = false): NoorWidgetData {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val theme = WidgetThemePalette.forId(prefs.getString(KEY_THEME_ID, "wada_pompeian_ivory"))
        val hasMomentFlag = prefs.getBoolean(KEY_HAS_MOMENT, false)
        val isTextOnly = prefs.getBoolean(KEY_IS_TEXT_ONLY, false)
        val imagePath = prefs.getString(KEY_IMAGE_PATH, null)
        val caption = prefs.getString(KEY_CAPTION, "")?.trim().orEmpty()
        val senderName = prefs.getString(KEY_SENDER_NAME, "Partner")?.trim().orEmpty()
            .ifEmpty { "Partner" }
        val timestampMs = readLong(prefs, KEY_TIMESTAMP_MS)
        val timeAgo = WidgetThemePalette.formatTimeAgo(timestampMs)

        val targetW = if (isMedium) 680 else 440
        val targetH = 440

        val photoBitmap = if (!isTextOnly && !imagePath.isNullOrBlank()) {
            decodeFramelessRoundedBitmap(
                path = imagePath,
                outWidth = targetW,
                outHeight = targetH,
            )
        } else {
            null
        }

        val bgCard = createLightGradientCard(
            width = targetW,
            height = targetH,
            topColor = theme.bgTopArgb,
            bottomColor = theme.bgBottomArgb,
        )

        return NoorWidgetData(
            bitmap = photoBitmap,
            backgroundCardBitmap = bgCard,
            caption = caption,
            senderName = senderName,
            timeAgo = timeAgo,
            hasMoment = hasMomentFlag && (photoBitmap != null || (isTextOnly && caption.isNotEmpty())),
            isTextOnly = isTextOnly && photoBitmap == null,
            theme = theme,
        )
    }

    private fun readLong(prefs: android.content.SharedPreferences, key: String): Long {
        val raw = prefs.all[key] ?: return 0L
        return when (raw) {
            is Long -> raw
            is Int -> raw.toLong()
            is String -> raw.toLongOrNull() ?: 0L
            else -> 0L
        }
    }

    /// Produces a frameless, borderless, edge-to-edge 23dp-style rounded photo bitmap.
    private fun decodeFramelessRoundedBitmap(
        path: String,
        outWidth: Int,
        outHeight: Int,
    ): Bitmap? {
        return try {
            val file = File(path)
            if (!file.exists() || !file.canRead()) return null

            val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
            BitmapFactory.decodeFile(path, bounds)
            if (bounds.outWidth <= 0 || bounds.outHeight <= 0) return null

            var sampleSize = 1
            while (bounds.outWidth / sampleSize > outWidth * 2 &&
                bounds.outHeight / sampleSize > outHeight * 2
            ) {
                sampleSize *= 2
            }

            val opts = BitmapFactory.Options().apply {
                inSampleSize = sampleSize
                inPreferredConfig = Bitmap.Config.ARGB_8888
            }
            val decoded = BitmapFactory.decodeFile(path, opts) ?: return null
            val framed = centerCropRounded(decoded, outWidth, outHeight, 48f)
            if (framed !== decoded) decoded.recycle()
            framed
        } catch (_: Throwable) {
            null
        }
    }

    private fun centerCropRounded(
        source: Bitmap,
        targetW: Int,
        targetH: Int,
        radiusPx: Float,
    ): Bitmap {
        val output = Bitmap.createBitmap(targetW, targetH, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(output)

        val srcAspect = source.width.toFloat() / source.height.toFloat()
        val dstAspect = targetW.toFloat() / targetH.toFloat()

        val srcRect = if (srcAspect > dstAspect) {
            val scaledW = (source.height * dstAspect).toInt()
            val left = (source.width - scaledW) / 2
            Rect(left, 0, left + scaledW, source.height)
        } else {
            val scaledH = (source.width / dstAspect).toInt()
            val top = (source.height - scaledH) / 2
            Rect(0, top, source.width, top + scaledH)
        }

        val rectF = RectF(0f, 0f, targetW.toFloat(), targetH.toFloat())
        val paint = Paint(Paint.ANTI_ALIAS_FLAG)
        canvas.drawRoundRect(rectF, radiusPx, radiusPx, paint)

        paint.xfermode = PorterDuffXfermode(PorterDuff.Mode.SRC_IN)
        canvas.drawBitmap(source, srcRect, rectF, paint)
        return output
    }

    private fun createLightGradientCard(
        width: Int,
        height: Int,
        topColor: Int,
        bottomColor: Int,
    ): Bitmap {
        val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
        val canvas = Canvas(bitmap)
        val rect = RectF(0f, 0f, width.toFloat(), height.toFloat())
        val bgPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
            shader = LinearGradient(
                0f,
                0f,
                0f,
                height.toFloat(),
                topColor,
                bottomColor,
                Shader.TileMode.CLAMP,
            )
        }
        canvas.drawRoundRect(rect, 48f, 48f, bgPaint)
        return bitmap
    }
}
