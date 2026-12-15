package com.example.pennypilot

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import androidx.exifinterface.media.ExifInterface
import com.googlecode.tesseract.android.TessBaseAPI
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

class MainActivity : FlutterFragmentActivity() {
    private val worker = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pennypilot/receipt_ocr")
            .setMethodCallHandler { call, result ->
                val path = call.arguments as? String
                if (call.method != "recognize" || path == null) {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                worker.execute {
                    val text = try {
                        recognize(path)
                    } catch (_: Exception) {
                        null
                    } catch (_: LinkageError) {
                        null
                    }
                    runOnUiThread {
                        if (text == null) result.error("ocr", "Cannot read this photo", null)
                        else result.success(text)
                    }
                }
            }
    }

    override fun onDestroy() {
        worker.shutdown()
        super.onDestroy()
    }

    private fun recognize(path: String): String? {
        val root = File(noBackupFilesDir, "ocr-4.1")
        val data = File(root, "tessdata")
        data.mkdirs()
        for (language in listOf("ell", "eng")) {
            val file = File(data, "$language.traineddata")
            if (!file.exists()) {
                val temp = File.createTempFile(language, ".tmp", data)
                try {
                    assets.open("tessdata/${file.name}").use { input ->
                        temp.outputStream().use { input.copyTo(it) }
                    }
                    check(temp.renameTo(file) || file.exists())
                } finally {
                    temp.delete()
                }
            }
        }

        val options = BitmapFactory.Options()
        options.inJustDecodeBounds = true
        BitmapFactory.decodeFile(path, options)
        while (maxOf(options.outWidth, options.outHeight) / options.inSampleSize > 3000) {
            options.inSampleSize *= 2
        }
        options.inJustDecodeBounds = false
        val rotation = ExifInterface(path).rotationDegrees
        val original = BitmapFactory.decodeFile(path, options) ?: return null
        val bitmap = if (rotation == 0) original else {
            val transform = Matrix().apply { postRotate(rotation.toFloat()) }
            Bitmap.createBitmap(original, 0, 0, original.width, original.height, transform, true)
                .also { original.recycle() }
        }
        val api = TessBaseAPI()
        try {
            check(api.init(root.absolutePath, "ell+eng"))
            api.setPageSegMode(TessBaseAPI.PageSegMode.PSM_SINGLE_BLOCK)
            api.setImage(bitmap)
            return api.getUTF8Text()
        } finally {
            api.recycle()
            bitmap.recycle()
        }
    }
}
