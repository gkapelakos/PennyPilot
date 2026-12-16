package com.example.pennypilot

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import androidx.exifinterface.media.ExifInterface
import android.util.Log
import com.google.android.gms.tasks.Tasks
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.text.TextRecognition
import com.google.mlkit.vision.text.chinese.ChineseTextRecognizerOptions
import com.google.mlkit.vision.text.devanagari.DevanagariTextRecognizerOptions
import com.google.mlkit.vision.text.japanese.JapaneseTextRecognizerOptions
import com.google.mlkit.vision.text.korean.KoreanTextRecognizerOptions
import com.google.mlkit.vision.text.latin.TextRecognizerOptions
import com.googlecode.tesseract.android.TessBaseAPI
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

class MainActivity : FlutterFragmentActivity() {
    private var permissionResult: MethodChannel.Result? = null

    override fun onRequestPermissionsResult(code: Int, permissions: Array<out String>, results: IntArray) {
        super.onRequestPermissionsResult(code, permissions, results)
        if (code == 741) {
            permissionResult?.success(Renewals.allowed(this))
            permissionResult = null
        }
    }

    private val worker = Executors.newSingleThreadExecutor()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pennypilot/home")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "pdf" -> {
                        val bytes = call.arguments as ByteArray
                        worker.execute {
                            val text = runCatching { readPdf(this, bytes) }.getOrNull()
                            runOnUiThread { result.success(text) }
                        }
                    }
                    "permission" -> {
                        if (Renewals.allowed(this)) result.success(true)
                        else if (permissionResult != null) result.success(false)
                        else {
                            permissionResult = result
                            requestPermissions(arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 741)
                        }
                    }
                    "renewals" -> {
                        Renewals.schedule(this, (call.arguments<List<String>>() ?: emptyList()).toSet())
                        result.success(null)
                    }
                    "publish" -> {
                        WalletWidget.publish(this, call.arguments() ?: emptyMap())
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pennypilot/receipt_ocr")
            .setMethodCallHandler { call, result ->
                val path = call.argument<String>("path")
                val model = call.argument<String>("model")
                if (call.method != "recognize" || path == null || model == null) {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                worker.execute {
                    val text = try {
                        recognize(path, model)
                    } catch (e: Exception) {
                        Log.w("ReceiptOCR", "$model failed: ${e.javaClass.simpleName}")
                        null
                    } catch (e: LinkageError) {
                        Log.w("ReceiptOCR", "$model unavailable: ${e.javaClass.simpleName}")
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

    // Both engines expect 8-bit channels. Wide-gamut PNG and camera images
    // can decode as RGBA_F16 even with inPreferredConfig set to ARGB_8888.
    private fun recognize(path: String, model: String): Any? {
        val options = BitmapFactory.Options()
        options.inJustDecodeBounds = true
        BitmapFactory.decodeFile(path, options)
        // BitmapFactory treats 0 as 1 internally, but a new Options object
        // can still report 0 after a bounds-only decode on Android 16.
        var sampleSize = 1
        val longest = maxOf(options.outWidth, options.outHeight)
        if (longest <= 0) return null
        while (longest / sampleSize > 3000) sampleSize *= 2
        options.inSampleSize = sampleSize
        options.inJustDecodeBounds = false
        val rotation = ExifInterface(path).rotationDegrees
        val original = BitmapFactory.decodeFile(path, options) ?: return null
        val oriented = if (rotation == 0) original else {
            val transform = Matrix().apply { postRotate(rotation.toFloat()) }
            Bitmap.createBitmap(original, 0, 0, original.width, original.height, transform, true)
                .also { original.recycle() }
        }
        val bitmap = if (oriented.config == Bitmap.Config.ARGB_8888) oriented else {
            checkNotNull(oriented.copy(Bitmap.Config.ARGB_8888, false)).also { oriented.recycle() }
        }
        try {
            if (model == "greek") return tesseract(bitmap)
            val client = when (model) {
                "chinese" -> TextRecognition.getClient(ChineseTextRecognizerOptions.Builder().build())
                "japanese" -> TextRecognition.getClient(JapaneseTextRecognizerOptions.Builder().build())
                "korean" -> TextRecognition.getClient(KoreanTextRecognizerOptions.Builder().build())
                "hindi" -> TextRecognition.getClient(DevanagariTextRecognizerOptions.Builder().build())
                else -> TextRecognition.getClient(TextRecognizerOptions.DEFAULT_OPTIONS)
            }
            try {
                val result = Tasks.await(client.process(InputImage.fromBitmap(bitmap, 0)))
                val rows = result.textBlocks.flatMap { block ->
                    block.lines.mapNotNull { line ->
                        val box = line.boundingBox ?: return@mapNotNull null
                        listOf(line.text, box.centerX(), box.centerY(), box.height(), line.angle.toDouble())
                    }
                }
                return if (rows.isEmpty()) result.text else rows
            } finally {
                client.close()
            }
        } finally {
            bitmap.recycle()
        }
    }

    private fun tesseract(bitmap: Bitmap): String? {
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

        val api = TessBaseAPI()
        try {
            check(api.init(root.absolutePath, "ell+eng"))
            api.setPageSegMode(TessBaseAPI.PageSegMode.PSM_SINGLE_BLOCK)
            api.setImage(bitmap)
            return api.getUTF8Text()
        } finally {
            api.recycle()
        }
    }
}
