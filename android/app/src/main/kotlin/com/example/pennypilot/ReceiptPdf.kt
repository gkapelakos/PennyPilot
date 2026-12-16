package com.example.pennypilot

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Color
import android.graphics.pdf.PdfRenderer
import android.os.ParcelFileDescriptor
import com.google.android.gms.tasks.Tasks
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import java.io.File

// Run on the same single worker as photo OCR. Unlink the temporary file
// immediately after opening the seekable descriptor required by PdfRenderer.
internal fun readPdf(context: Context, bytes: ByteArray): String {
    require(bytes.size in 5..3_000_000)
    val file = File.createTempFile("receipt", ".pdf", context.cacheDir)
    val fd = try {
        file.writeBytes(bytes)
        ParcelFileDescriptor.open(file, ParcelFileDescriptor.MODE_READ_ONLY)
    } finally {
        file.delete()
    }
    val text = StringBuilder()
    fd.use {
        PdfRenderer(fd).use { pdf ->
            val reader = TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
            try {
                for (i in 0 until minOf(pdf.pageCount, 3)) {
                    pdf.openPage(i).use { page ->
                        val scale = 2000.0 / maxOf(page.width, page.height)
                        val image = Bitmap.createBitmap((page.width * scale).toInt().coerceIn(1, 2000),
                            (page.height * scale).toInt().coerceIn(1, 2000), Bitmap.Config.ARGB_8888)
                        try {
                            image.eraseColor(Color.WHITE)
                            page.render(image, null, null, PdfRenderer.Page.RENDER_MODE_FOR_DISPLAY)
                            text.appendLine(Tasks.await(reader.process(InputImage.fromBitmap(image, 0))).text)
                        } finally {
                            image.recycle()
                        }
                    }
                }
            } finally {
                reader.close()
            }
        }
    }
    return text.toString().take(50000)
}
