package com.dnatechy.kallahpos

import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.ContentValues
import android.content.Intent
import androidx.core.content.FileProvider
import android.os.Build
import android.os.Environment
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.security.MessageDigest

class MainActivity : FlutterFragmentActivity() {
    private val downloadsChannel = "kallah/secret_db_exports"
    private val whatsappChannel = "kallah/whatsapp_direct"
    private val instagramChannel = "kallah/instagram_direct"
    private val appUpdaterChannel = "kallah/app_updater"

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
        // Direct Android WhatsApp attachment draft, never a generic share chooser.
                MethodChannel(flutterEngine.dartExecutor.binaryMessenger, whatsappChannel)
                    .setMethodCallHandler { call, result ->
                        if (call.method != "openAttachmentDraft") {
                            result.notImplemented()
                            return@setMethodCallHandler
                        }
                        val bytes = call.argument<ByteArray>("bytes")
                        val filename = call.argument<String>("filename")
                        val mimeType = call.argument<String>("mimeType")
                        val caption = call.argument<String>("caption") ?: ""
                        val phone = call.argument<String>("phone")
                        if (bytes == null || bytes.isEmpty() || bytes.size > 20 * 1024 * 1024 ||
                            filename == null || !Regex(
                                """^[A-Za-z0-9][A-Za-z0-9._-]{0,79}\.(png|jpe?g|pdf)$""",
                                RegexOption.IGNORE_CASE
                            ).matches(filename) ||
                            mimeType !in setOf("image/png", "image/jpeg", "application/pdf") ||
                            (phone != null && !Regex("^[0-9]{10,15}$").matches(phone))) {
                            result.error("INVALID_SHARE", "Invalid attachment, type or phone", null)
                            return@setMethodCallHandler
                        }
        
                        Thread({
                            try {
                                // Reuse the existing share_plus FileProvider instead of adding
                                // another manifest provider, permissions, or resource XML.
                                val shareRoot = File(cacheDir, "share_plus")
                                if (!shareRoot.isDirectory && !shareRoot.mkdirs()) {
                                    throw IOException("Cannot create temporary share directory")
                                }
                                val file = File(shareRoot, "kallah_${System.nanoTime()}_${filename}")
                                file.outputStream().use { it.write(bytes) }
                                val fileUri = FileProvider.getUriForFile(
                                    this, "$packageName.flutter.share_provider", file
                                )
                                runOnUiThread {
                                    try {
                                        val intent = Intent(Intent.ACTION_SEND).apply {
                                            type = mimeType
                                            putExtra(Intent.EXTRA_STREAM, fileUri)
                                            putExtra(Intent.EXTRA_TEXT, caption)
                                            clipData = ClipData.newUri(contentResolver, filename, fileUri)
                                            addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                            if (!phone.isNullOrBlank()) {
                                                // Unofficial routing hint, not a WhatsApp API guarantee.
                                                putExtra("jid", "$phone@s.whatsapp.net")
                                            }
                                        }
                                        var opened = false
                                        for (targetPackage in listOf("com.whatsapp", "com.whatsapp.w4b")) {
                                            intent.setPackage(targetPackage)
                                            try {
                                                startActivity(intent)
                                                opened = true
                                                break
                                            } catch (_: ActivityNotFoundException) {
                                                // Try WhatsApp Business when regular WhatsApp is absent.
                                            }
                                        }
                                        if (opened) {
                                            result.success(null)
                                        } else {
                                            result.error(
                                                "WHATSAPP_NOT_FOUND",
                                                "Install WhatsApp or WhatsApp Business to share this file",
                                                null
                                            )
                                        }
                                    } catch (error: Exception) {
                                        result.error(
                                            "WHATSAPP_OPEN_FAILED",
                                            error.message ?: "WhatsApp could not open",
                                            null
                                        )
                                    }
                                }
                            } catch (error: Exception) {
                                runOnUiThread {
                                    result.error(
                                        "WHATSAPP_FILE_FAILED",
                                        error.message ?: "Cannot prepare attachment",
                                        null
                                    )
                                }
                            }
                        }, "kallah-whatsapp-share").start()
                    }

        // Instagram media composer's channel is independent of WhatsApp sharing.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, instagramChannel)
            .setMethodCallHandler { call, result ->
                if (call.method != "openImageDraft") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }

                val bytes = call.argument<ByteArray>("bytes")
                val filename = call.argument<String>("filename")
                val mimeType = call.argument<String>("mimeType")
                val caption = call.argument<String>("caption") ?: ""
                val destination = call.argument<String>("destination")
                val metaAppId = call.argument<String>("metaAppId") ?: ""
                val lowercaseName = filename?.lowercase() ?: ""
                val validName = filename != null && Regex(
                    """^[A-Za-z0-9][A-Za-z0-9._-]{0,79}\.(png|jpe?g)$""",
                    RegexOption.IGNORE_CASE
                ).matches(filename)
                val validType = (mimeType == "image/png" && lowercaseName.endsWith(".png")) ||
                    (mimeType == "image/jpeg" &&
                        (lowercaseName.endsWith(".jpg") || lowercaseName.endsWith(".jpeg")))

                if (bytes == null || bytes.isEmpty() || bytes.size > 20 * 1024 * 1024 ||
                    !validName || !validType || destination !in setOf("post", "story") ||
                    (destination == "story" && !Regex("""^[0-9]{5,30}$""").matches(metaAppId))) {
                    result.error("INVALID_INSTAGRAM_SHARE", "Invalid image, destination or Meta App ID", null)
                    return@setMethodCallHandler
                }

                // Keep file I/O off the UI thread; reuse share_plus' existing
                // FileProvider and cache directory (no new provider or permissions).
                Thread({
                    try {
                        val shareRoot = File(cacheDir, "share_plus")
                        if (!shareRoot.isDirectory && !shareRoot.mkdirs()) {
                            throw IOException("Cannot create temporary share directory")
                        }
                        val file = File(
                            shareRoot,
                            "kallah_instagram_" + System.nanoTime() + "_" + filename
                        )
                        file.outputStream().use { it.write(bytes) }
                        val fileUri = FileProvider.getUriForFile(
                            this, "$packageName.flutter.share_provider", file
                        )

                        runOnUiThread {
                            try {
                                val instagramPackage = "com.instagram.android"
                                try {
                                    packageManager.getPackageInfo(instagramPackage, 0)
                                } catch (_: android.content.pm.PackageManager.NameNotFoundException) {
                                    result.error(
                                        "INSTAGRAM_NOT_FOUND",
                                        "Install Instagram on this Android device to share an image",
                                        null
                                    )
                                    return@runOnUiThread
                                }

                                grantUriPermission(
                                    instagramPackage, fileUri, Intent.FLAG_GRANT_READ_URI_PERMISSION
                                )
                                fun baseIntent(action: String) = Intent(action).apply {
                                    setPackage(instagramPackage)
                                    type = mimeType
                                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                    clipData = ClipData.newUri(contentResolver, filename, fileUri)
                                }

                                if (destination == "story") {
                                    val storyIntent = Intent("com.instagram.share.ADD_TO_STORY").apply {
                                        setPackage(instagramPackage)
                                        setDataAndType(fileUri, mimeType)
                                        putExtra("source_application", metaAppId)
                                        clipData = ClipData.newUri(contentResolver, filename, fileUri)
                                        addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                                    }
                                    try {
                                        startActivity(storyIntent)
                                        result.success(null)
                                    } catch (_: ActivityNotFoundException) {
                                        result.error(
                                            "INSTAGRAM_STORY_UNAVAILABLE",
                                            "This Instagram version cannot open the Story editor",
                                            null
                                        )
                                    }
                                } else {
                                    // Prefer Instagram's feed-specific intent; fall back
                                    // to package-scoped ACTION_SEND for other versions.
                                    val postIntent = baseIntent("com.instagram.share.ADD_TO_FEED")
                                    postIntent.putExtra(Intent.EXTRA_STREAM, fileUri)
                                    postIntent.putExtra(Intent.EXTRA_TEXT, caption)
                                    val fallbackIntent = baseIntent(Intent.ACTION_SEND)
                                    fallbackIntent.putExtra(Intent.EXTRA_STREAM, fileUri)
                                    fallbackIntent.putExtra(Intent.EXTRA_TEXT, caption)

                                    try {
                                        startActivity(postIntent)
                                        result.success(null)
                                    } catch (_: ActivityNotFoundException) {
                                        try {
                                            startActivity(fallbackIntent)
                                            result.success(null)
                                        } catch (_: ActivityNotFoundException) {
                                            result.error(
                                                "INSTAGRAM_POST_UNAVAILABLE",
                                                "This Instagram version cannot accept the image Post",
                                                null
                                            )
                                        }
                                    }
                                }
                            } catch (error: Exception) {
                                result.error(
                                    "INSTAGRAM_OPEN_FAILED",
                                    error.message ?: "Instagram could not open the editor",
                                    null
                                )
                            }
                        }
                    } catch (error: Exception) {
                        runOnUiThread {
                            result.error(
                                "INSTAGRAM_IMAGE_FAILED",
                                error.message ?: "Cannot prepare Instagram image",
                                null
                            )
                        }
                    }
                }, "kallah-instagram-share").start()
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, appUpdaterChannel)
            .setMethodCallHandler { call, result ->
                if (call.method != "installApk") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val apkPath = call.argument<String>("apkPath")
                val expectedSha256 = call.argument<String>("expectedSha256")?.trim()?.lowercase()
                if (apkPath.isNullOrBlank() ||
                    expectedSha256.isNullOrBlank() ||
                    !Regex("^[0-9a-f]{64}$").matches(expectedSha256)) {
                    result.error("INVALID_APK_UPDATE", "APK path or SHA-256 hash is invalid", null)
                    return@setMethodCallHandler
                }

                Thread({
                    try {
                        val targetFile = verifyAndPrepareUpdateApk(File(apkPath), expectedSha256)
                        val apkUri = FileProvider.getUriForFile(
                            this, "$packageName.flutter.share_provider", targetFile
                        )
                        runOnUiThread {
                            try {
                                val installIntent = Intent(Intent.ACTION_VIEW).apply {
                                    setDataAndType(apkUri, "application/vnd.android.package-archive")
                                    clipData = ClipData.newUri(contentResolver, targetFile.name, apkUri)
                                    addFlags(
                                        Intent.FLAG_GRANT_READ_URI_PERMISSION or
                                            Intent.FLAG_ACTIVITY_NEW_TASK
                                    )
                                }
                                startActivity(installIntent)
                                result.success(null)
                            } catch (error: Exception) {
                                result.error(
                                    "INSTALLER_OPEN_FAILED",
                                    error.message ?: "Android package installer could not open",
                                    null
                                )
                            }
                        }
                    } catch (error: SecurityException) {
                        runOnUiThread {
                            result.error("SHA256_MISMATCH", error.message ?: "APK verification failed", null)
                        }
                    } catch (error: Exception) {
                        runOnUiThread {
                            result.error(
                                "APK_PREPARE_FAILED",
                                error.message ?: "Cannot prepare downloaded APK for installation",
                                null
                            )
                        }
                    }
                }, "kallah-apk-installer").start()
            }
    }

    private fun verifyAndPrepareUpdateApk(source: File, expectedSha256: String): File {
        val temporaryRoot = cacheDir.canonicalPath + File.separator
        val apkFile = source.canonicalFile
        if (!apkFile.path.startsWith(temporaryRoot) ||
            !apkFile.isFile ||
            apkFile.length() <= 0L ||
            !apkFile.name.endsWith(".apk", ignoreCase = true)) {
            throw SecurityException("Update APK must be a non-empty file inside app cache")
        }

        val digest = MessageDigest.getInstance("SHA-256")
        apkFile.inputStream().use { input ->
            val buffer = ByteArray(64 * 1024)
            while (true) {
                val read = input.read(buffer)
                if (read <= 0) break
                digest.update(buffer, 0, read)
            }
        }
        val actualSha256 = digest.digest().joinToString("") { "%02x".format(it) }
        if (actualSha256 != expectedSha256) {
            apkFile.delete()
            throw SecurityException("Downloaded APK failed SHA-256 integrity verification")
        }

        val shareRoot = File(cacheDir, "share_plus").canonicalFile
        if (!shareRoot.isDirectory && !shareRoot.mkdirs()) {
            throw IOException("Cannot create temporary installer directory")
        }
        val shareRootPrefix = shareRoot.path + File.separator
        if (apkFile.path.startsWith(shareRootPrefix)) {
            return apkFile
        }
        val targetFile = File(shareRoot, "kallah-pos-update.apk")
        apkFile.inputStream().use { input ->
            targetFile.outputStream().use { output ->
                input.copyTo(output, bufferSize = 64 * 1024)
            }
        }
        return targetFile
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
