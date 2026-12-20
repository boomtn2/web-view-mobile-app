package com.example.webview

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ImageDecoder
import android.graphics.Rect
import android.os.Build
import java.io.ByteArrayOutputStream
import java.io.File
import kotlin.math.ceil
import kotlin.math.max

// Chạy trên hàng đợi nền. Cắt giữa ảnh giống BoxFit.cover, không đổi ảnh gốc.
internal object CoverThumbnail {
    @Suppress("DEPRECATION")
    fun encode(path: String, width: Int, height: Int): ByteArray? {
        if (Build.VERSION.SDK_INT < 28 || width !in 1..1024 || height !in 1..1536) return null
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(path, bounds)
        if (bounds.outMimeType !in listOf("image/jpeg", "image/png", "image/webp")) return null
        if (bounds.outWidth <= width || bounds.outHeight <= height) return null
        val bitmap = ImageDecoder.decodeBitmap(ImageDecoder.createSource(File(path))) { decoder, info, _ ->
            require(!info.isAnimated)
            val scale = max(width.toDouble() / info.size.width, height.toDouble() / info.size.height)
            require(scale < 1)
            val w = ceil(info.size.width * scale).toInt()
            val h = ceil(info.size.height * scale).toInt()
            require(w.toLong() * h <= 4_000_000)
            decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
            decoder.setTargetSize(w, h)
            val x = (w - width) / 2
            val y = (h - height) / 2
            decoder.crop = Rect(x, y, x + width, y + height)
        }
        return try {
            val format = if (Build.VERSION.SDK_INT >= 30) Bitmap.CompressFormat.WEBP_LOSSY else Bitmap.CompressFormat.WEBP
            val stream = ByteArrayOutputStream()
            if (bitmap.compress(format, 82, stream)) stream.toByteArray() else null
        } finally {
            bitmap.recycle()
        }
    }
}
