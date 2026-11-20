package com.example.app_kallah_pos

import android.content.ContentValues
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException

class MainActivity : FlutterFragmentActivity() {
    private val downloadsChannel = "kallah/secret_db_exports"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, downloadsChannel)
            .setMethodCallHandler { call, result ->
                if (call.method != "saveToPublicDownloads") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }

                val sourcePath = call.argument<String>("sourcePath")
                val displayName = call.argument<String>("displayName")
                if (sourcePath.isNullOrBlank() || displayName.isNullOrBlank()) {
                    result.error("INVALID_EXPORT", "Export file path/name is missing", null)
                    return@setMethodCallHandler
                }

                // Copy large CSV/ZIP files without loading them into app memory
                // or blocking the Flutter/Android UI thread.
                Thread({
                    try {
                        val savedUri = writePublicDownload(File(sourcePath), displayName)
                        runOnUiThread { result.success(savedUri) }
                    } catch (error: Exception) {
                        runOnUiThread {
                            result.error(
                                "DOWNLOAD_SAVE_FAILED",
                                error.message ?: "Cannot save in device Downloads",
                                null
                            )
                        }
                    }
                }, "kallah-public-download").start()
            }
    }

    private fun writePublicDownload(source: File, displayName: String): String {
        // MediaStore.Downloads is available on Android 10+ and does not
        // require MANAGE_EXTERNAL_STORAGE or broad storage permissions.
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            throw IOException(
                "Public Downloads export requires Android 10 or later on this build"
            )
        }

        // Only accept the app's own temporary CSV/ZIP export, never a
        // caller-supplied path outside the temporary/cache directory.
        val temporaryRoot = cacheDir.canonicalPath + File.separator
        val exportFile = source.canonicalFile
        if (!exportFile.path.startsWith(temporaryRoot) || !exportFile.isFile) {
            throw SecurityException("Export source must be an app temporary file")
        }
        if (!Regex(
                """^[A-Za-z0-9][A-Za-z0-9._-]{0,159}\.(csv|zip)$""",
                RegexOption.IGNORE_CASE
            ).matches(displayName)) {
            throw SecurityException("Only safe CSV and ZIP download names are allowed")
        }

        val mimeType = if (displayName.endsWith(".csv", ignoreCase = true)) {
            "text/csv"
        } else {
            "application/zip"
        }
        val values = ContentValues().apply {
            put(MediaStore.MediaColumns.DISPLAY_NAME, displayName)
            put(MediaStore.MediaColumns.MIME_TYPE, mimeType)
            put(MediaStore.MediaColumns.RELATIVE_PATH, Environment.DIRECTORY_DOWNLOADS)
            put(MediaStore.MediaColumns.IS_PENDING, 1)
        }

        val resolver = contentResolver
        val uri = resolver.insert(MediaStore.Downloads.EXTERNAL_CONTENT_URI, values)
            ?: throw IOException("MediaStore could not create a public Downloads file")
        var published = false
        try {
            val output = resolver.openOutputStream(uri, "w")
                ?: throw IOException("MediaStore did not open the Downloads destination")
            output.use { destination ->
                exportFile.inputStream().use { input ->
                    input.copyTo(destination, bufferSize = 64 * 1024)
                }
            }
            val ready = ContentValues().apply {
                put(MediaStore.MediaColumns.IS_PENDING, 0)
            }
            if (resolver.update(uri, ready, null, null) < 1) {
                throw IOException("Could not publish the downloaded file")
            }
            published = true
            return uri.toString()
        } finally {
            if (!published) {
                // Do not leave incomplete plaintext exports in public storage.
                resolver.delete(uri, null, null)
            }
        }
    }
}
