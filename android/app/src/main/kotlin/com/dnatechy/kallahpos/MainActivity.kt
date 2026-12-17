package com.dnatechy.kallahpos

import android.Manifest
import android.annotation.SuppressLint
import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.app.PendingIntent
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothClass
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothSocket
import android.content.ActivityNotFoundException
import android.content.BroadcastReceiver
import android.content.ClipData
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.hardware.usb.UsbConstants
import android.hardware.usb.UsbDevice
import android.hardware.usb.UsbEndpoint
import android.hardware.usb.UsbInterface
import android.hardware.usb.UsbManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import android.os.Build
import android.os.Environment
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.FlutterInjector
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.security.MessageDigest
import java.util.UUID

class MainActivity : FlutterFragmentActivity() {
    private val downloadsChannel = "kallah/secret_db_exports"
    private val whatsappChannel = "kallah/whatsapp_direct"
    private val instagramChannel = "kallah/instagram_direct"
    private val appUpdaterChannel = "kallah/app_updater"
    private val usbPrinterChannel = "kallah/usb_printer"
    private val btPrinterChannel = "kallah/bt_printer"
    private val feedbackRecorderChannel = "kallah/feedback_recorder"
    private val feedbackRecorder = FeedbackRecorder()
    private val feedbackExecutor = java.util.concurrent.Executors.newSingleThreadExecutor()
    private val usbPermissionAction = "com.dnatechy.kallahpos.USB_PRINTER_PERMISSION"
    private val btPermissionRequestCode = 9412
    private val sppUuid: UUID = UUID.fromString("00001101-0000-1000-8000-00805F9B34FB")
    private var activeUsbReceiver: BroadcastReceiver? = null
    private var pendingBtPermissionResult: MethodChannel.Result? = null
    private val mainHandler = Handler(Looper.getMainLooper())

    private var pendingSyncChannel: MethodChannel? = null

    override fun onResume() {
        super.onResume()
        PendingBillJobs.foregroundResumed = true
    }

    override fun onPause() {
        PendingBillJobs.foregroundResumed = false
        PendingBillJobs.ensurePeriodicScheduled(applicationContext)
        super.onPause()
    }

    override fun onDestroy() {
        PendingBillJobs.foregroundResumed = false
        PendingBillJobs.detachUi(pendingSyncChannel)
        feedbackExecutor.execute { feedbackRecorder.cancel() }
        feedbackExecutor.shutdown()
        unregisterUsbReceiver()
        pendingBtPermissionResult?.success(false)
        pendingBtPermissionResult = null
        super.onDestroy()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        if (requestCode == btPermissionRequestCode) {
            val pending = pendingBtPermissionResult
            pendingBtPermissionResult = null
            val granted = grantResults.isNotEmpty() &&
                grantResults.all { it == PackageManager.PERMISSION_GRANTED }
            pending?.success(granted)
            return
        }
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
    }

    private fun unregisterUsbReceiver() {
        val receiver = activeUsbReceiver ?: return
        activeUsbReceiver = null
        try {
            unregisterReceiver(receiver)
        } catch (_: Exception) {
            // Receiver may already be unregistered.
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val syncChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "kallah/pending_sync")
        pendingSyncChannel = syncChannel
        PendingBillJobs.attachUi(syncChannel)
        syncChannel.setMethodCallHandler { call, result ->
            when (call.method) {
                "attachForeground" -> PendingBillJobs.waitForWorker(result)
                "schedule" -> {
                    try { result.success(PendingBillJobs.schedule(applicationContext)) }
                    catch (_: Exception) { result.error("SYNC_JOB_UNAVAILABLE", "Background sync will retry on app resume", null) }
                }
                else -> result.notImplemented()
            }
        }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, feedbackRecorderChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        val path = call.argument<String>("path") ?: call.argument<String>("outputPath")
                        val width = call.argument<Int>("width") ?: 480
                        val height = call.argument<Int>("height") ?: 800
                        val fps = call.argument<Int>("fps") ?: 15
                        if (path.isNullOrBlank()) {
                            result.error("INVALID_ARGS", "Output path required", null)
                            return@setMethodCallHandler
                        }
                        feedbackExecutor.execute {
                            try {
                                feedbackRecorder.start(path, width, height, fps)
                                mainHandler.post { result.success(true) }
                            } catch (e: Exception) {
                                mainHandler.post {
                                    result.error("FEEDBACK_START_FAILED", e.message ?: "Failed to start encoder", null)
                                }
                            }
                        }
                    }
                    "addFrame" -> {
                        val bytes = call.argument<ByteArray>("rgba") ?: call.argument<ByteArray>("bytes")
                        val width = call.argument<Int>("width") ?: 0
                        val height = call.argument<Int>("height") ?: 0
                        if (bytes == null || width <= 0 || height <= 0) {
                            result.success(false)
                            return@setMethodCallHandler
                        }
                        feedbackExecutor.execute {
                            try {
                                feedbackRecorder.addFrame(bytes, width, height)
                                mainHandler.post { result.success(true) }
                            } catch (_: Exception) {
                                mainHandler.post { result.success(false) }
                            }
                        }
                    }
                    "finish" -> {
                        val audioPath = call.argument<String>("audioPath")
                        feedbackExecutor.execute {
                            try {
                                val outPath = feedbackRecorder.finish(audioPath)
                                mainHandler.post { result.success(outPath) }
                            } catch (e: Exception) {
                                mainHandler.post {
                                    result.error("FEEDBACK_FINISH_FAILED", e.message ?: "Failed to finalize video", null)
                                }
                            }
                        }
                    }
                    "cancel" -> {
                        feedbackExecutor.execute {
                            feedbackRecorder.cancel()
                            mainHandler.post { result.success(true) }
                        }
                    }
                    else -> result.notImplemented()
                }
            }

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

        // Direct Android USB Host (OTG) ESC/POS printer discovery & raw bulk write.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, usbPrinterChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "listUsbPrinters" -> {
                        try {
                            result.success(listConnectedUsbPrinters())
                        } catch (error: Exception) {
                            result.error(
                                "USB_LIST_FAILED",
                                error.message ?: "Cannot enumerate USB printers",
                                null
                            )
                        }
                    }
                    "requestPermission" -> {
                        val endpoint = call.argument<String>("endpoint")?.trim()?.lowercase()
                        if (endpoint.isNullOrBlank()) {
                            result.error("INVALID_USB_ENDPOINT", "USB endpoint is required", null)
                            return@setMethodCallHandler
                        }
                        requestUsbPrinterPermission(endpoint, result)
                    }
                    "writeBytes" -> {
                        val endpoint = call.argument<String>("endpoint")?.trim()?.lowercase()
                        val bytes = call.argument<ByteArray>("bytes")
                        if (endpoint.isNullOrBlank() || bytes == null || bytes.isEmpty() ||
                            bytes.size > 4 * 1024 * 1024) {
                            result.error("INVALID_USB_JOB", "USB endpoint or payload is invalid", null)
                            return@setMethodCallHandler
                        }
                        Thread({
                            try {
                                writeBytesToUsbPrinter(endpoint, bytes)
                                runOnUiThread { result.success(null) }
                            } catch (error: Exception) {
                                runOnUiThread {
                                    result.error(
                                        "USB_WRITE_FAILED",
                                        error.message ?: "Failed to print to USB printer",
                                        null
                                    )
                                }
                            }
                        }, "kallah-usb-print").start()
                    }
                    else -> result.notImplemented()
                }
            }

        // Direct Android Bluetooth Classic (SPP) printer discovery & raw RFCOMM write.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, btPrinterChannel)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "hasPermission" -> result.success(hasBluetoothConnectPermission())
                    "requestPermission" -> requestBluetoothConnectPermission(result)
                    "listPairedPrinters" -> {
                        try {
                            result.success(listPairedBluetoothPrinters())
                        } catch (error: Exception) {
                            result.error(
                                "BT_LIST_FAILED",
                                error.message ?: "Cannot list paired Bluetooth printers",
                                null
                            )
                        }
                    }
                    "writeBytes" -> {
                        val address = call.argument<String>("address")?.trim()?.uppercase()
                        val bytes = call.argument<ByteArray>("bytes")
                        if (address.isNullOrBlank() || bytes == null || bytes.isEmpty() ||
                            bytes.size > 4 * 1024 * 1024) {
                            result.error("INVALID_BT_JOB", "Bluetooth address or payload is invalid", null)
                            return@setMethodCallHandler
                        }
                        Thread({
                            try {
                                writeBytesToBluetoothPrinter(address, bytes)
                                runOnUiThread { result.success(null) }
                            } catch (error: Exception) {
                                runOnUiThread {
                                    result.error(
                                        "BT_WRITE_FAILED",
                                        error.message ?: "Failed to print to Bluetooth printer",
                                        null
                                    )
                                }
                            }
                        }, "kallah-bt-print").start()
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun hasBluetoothConnectPermission(): Boolean {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) return true
        return ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.BLUETOOTH_CONNECT
        ) == PackageManager.PERMISSION_GRANTED
    }

    private fun requestBluetoothConnectPermission(result: MethodChannel.Result) {
        if (hasBluetoothConnectPermission()) {
            result.success(true)
            return
        }
        pendingBtPermissionResult?.success(false)
        pendingBtPermissionResult = result
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.BLUETOOTH_CONNECT),
            btPermissionRequestCode
        )
    }

    private fun getBluetoothAdapter(): BluetoothAdapter? {
        val manager = getSystemService(Context.BLUETOOTH_SERVICE) as? BluetoothManager
        return manager?.adapter
    }

    @SuppressLint("MissingPermission")
    private fun listPairedBluetoothPrinters(): List<Map<String, Any>> {
        if (!hasBluetoothConnectPermission()) return emptyList()
        val adapter = getBluetoothAdapter() ?: return emptyList()
        if (!adapter.isEnabled) return emptyList()
        val entries = mutableListOf<Map<String, Any>>()
        for (device in adapter.bondedDevices ?: emptySet()) {
            val majorClass = device.bluetoothClass?.majorDeviceClass ?: 0
            val deviceName = device.name ?: ""
            val isImaging = majorClass == BluetoothClass.Device.Major.IMAGING ||
                Regex(
                    """printer|pos|thermal|mtp|rpp|bt-?58|bt-?80|tvs|rugtek|xprinter|rongta|epson|star|everycom|shreyans|bluprints|sunmi|hoin|gprinter|bixolon""",
                    RegexOption.IGNORE_CASE
                ).containsMatchIn(deviceName)
            entries.add(
                mapOf(
                    "name" to deviceName,
                    "address" to (device.address ?: ""),
                    "isPrinterClass" to isImaging
                )
            )
        }
        entries.sortWith(
            compareByDescending<Map<String, Any>> { it["isPrinterClass"] == true }
                .thenBy { (it["name"] as? String ?: "").lowercase() }
        )
        return entries
    }

    @SuppressLint("MissingPermission")
    private fun writeBytesToBluetoothPrinter(address: String, bytes: ByteArray) {
        if (!hasBluetoothConnectPermission()) {
            throw SecurityException("Bluetooth permission not granted")
        }
        val adapter = getBluetoothAdapter()
            ?: throw IOException("Bluetooth is not available on this device")
        if (!adapter.isEnabled) {
            throw IOException("Bluetooth is turned OFF. Turn on Bluetooth and try again.")
        }
        val device: BluetoothDevice = adapter.getRemoteDevice(address)
        try {
            if (adapter.isDiscovering) adapter.cancelDiscovery()
        } catch (_: Exception) {}

        var socket: BluetoothSocket? = null
        try {
            socket = try {
                val s = device.createRfcommSocketToServiceRecord(sppUuid)
                try {
                    s.connect()
                    s
                } catch (e: Exception) {
                    try { s.close() } catch (_: Exception) {}
                    throw e
                }
            } catch (_: Exception) {
                // Fallback to insecure RFCOMM SPP for older ESC/POS thermal printers.
                val fallback = device.createInsecureRfcommSocketToServiceRecord(sppUuid)
                fallback.connect()
                fallback
            }
            val out = socket.outputStream
            // 1 KB paced chunks match BT RFCOMM SPP MTU & thermal UART FIFOs
            // so trailing ESC/POS auto-cut bytes are never truncated.
            val chunkSize = 1024
            var offset = 0
            while (offset < bytes.size) {
                val len = minOf(chunkSize, bytes.size - offset)
                out.write(bytes, offset, len)
                out.flush()
                offset += len
                if (offset < bytes.size) {
                    Thread.sleep(22L)
                }
            }
            out.flush()
            // Allow printer Bluetooth + thermal head buffer to drain trailing cut command.
            val drainMs = minOf(1500L, maxOf(900L, bytes.size / 120L))
            Thread.sleep(drainMs)
        } finally {
            try {
                socket?.close()
            } catch (_: Exception) {}
        }
    }

    private fun usbEndpointKey(device: UsbDevice): String =
        "%04x:%04x".format(device.vendorId, device.productId)

    private fun findPrinterInterfaceAndEndpoint(device: UsbDevice): Pair<UsbInterface, UsbEndpoint>? {
        var fallback: Pair<UsbInterface, UsbEndpoint>? = null
        for (i in 0 until device.interfaceCount) {
            val iface = device.getInterface(i)
            for (e in 0 until iface.endpointCount) {
                val ep = iface.getEndpoint(e)
                if (ep.type == UsbConstants.USB_ENDPOINT_XFER_BULK &&
                    ep.direction == UsbConstants.USB_DIR_OUT) {
                    if (iface.interfaceClass == UsbConstants.USB_CLASS_PRINTER ||
                        device.deviceClass == UsbConstants.USB_CLASS_PRINTER) {
                        return Pair(iface, ep)
                    }
                    if (fallback == null) {
                        fallback = Pair(iface, ep)
                    }
                }
            }
        }
        return fallback
    }

    private fun isUsbPrinterClass(device: UsbDevice): Boolean {
        if (device.deviceClass == UsbConstants.USB_CLASS_PRINTER) return true
        for (i in 0 until device.interfaceCount) {
            if (device.getInterface(i).interfaceClass == UsbConstants.USB_CLASS_PRINTER) {
                return true
            }
        }
        return false
    }

    private fun listConnectedUsbPrinters(): List<Map<String, Any>> {
        val usbManager = getSystemService(Context.USB_SERVICE) as? UsbManager ?: return emptyList()
        val entries = mutableListOf<Map<String, Any>>()
        for (device in usbManager.deviceList.values) {
            // Only list USB devices that expose a Bulk-OUT endpoint (printers / serial thermal printers).
            val hasBulkOut = findPrinterInterfaceAndEndpoint(device) != null
            if (!hasBulkOut) continue
            val isPrinter = isUsbPrinterClass(device)
            val productName = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                device.productName ?: ""
            } else {
                ""
            }
            val manufacturerName = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
                device.manufacturerName ?: ""
            } else {
                ""
            }
            entries.add(
                mapOf(
                    "endpoint" to usbEndpointKey(device),
                    "deviceName" to device.deviceName,
                    "vendorId" to device.vendorId,
                    "productId" to device.productId,
                    "productName" to productName,
                    "manufacturerName" to manufacturerName,
                    "hasPermission" to usbManager.hasPermission(device),
                    "isPrinterClass" to isPrinter
                )
            )
        }
        // Sort genuine USB printer class devices first.
        entries.sortByDescending { it["isPrinterClass"] == true }
        return entries
    }

    private fun findUsbDeviceByEndpoint(usbManager: UsbManager, endpoint: String): UsbDevice? {
        for (device in usbManager.deviceList.values) {
            if (usbEndpointKey(device) == endpoint || device.deviceName.lowercase() == endpoint) {
                return device
            }
        }
        return null
    }

    private fun requestUsbPrinterPermission(endpoint: String, result: MethodChannel.Result) {
        val usbManager = getSystemService(Context.USB_SERVICE) as? UsbManager
        if (usbManager == null) {
            result.error("USB_UNAVAILABLE", "USB Host service is unavailable on this device", null)
            return
        }
        val device = findUsbDeviceByEndpoint(usbManager, endpoint)
        if (device == null) {
            result.success(false)
            return
        }
        if (usbManager.hasPermission(device)) {
            result.success(true)
            return
        }

        unregisterUsbReceiver()
        var completed = false
        val timeoutRunnable = Runnable {
            if (!completed) {
                completed = true
                unregisterUsbReceiver()
                result.success(usbManager.hasPermission(device))
            }
        }
        val receiver = object : BroadcastReceiver() {
            override fun onReceive(context: Context?, intent: Intent?) {
                if (intent?.action != usbPermissionAction || completed) return
                completed = true
                mainHandler.removeCallbacks(timeoutRunnable)
                unregisterUsbReceiver()
                val granted = intent.getBooleanExtra(UsbManager.EXTRA_PERMISSION_GRANTED, false) ||
                    usbManager.hasPermission(device)
                result.success(granted)
            }
        }
        activeUsbReceiver = receiver
        val filter = IntentFilter(usbPermissionAction)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(receiver, filter, Context.RECEIVER_NOT_EXPORTED)
        } else {
            @Suppress("DEPRECATION")
            registerReceiver(receiver, filter)
        }

        val explicitIntent = Intent(usbPermissionAction).apply { setPackage(packageName) }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or
            (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) PendingIntent.FLAG_MUTABLE else 0)
        val pendingIntent = PendingIntent.getBroadcast(this, 0, explicitIntent, flags)
        mainHandler.postDelayed(timeoutRunnable, 20_000L)
        usbManager.requestPermission(device, pendingIntent)
    }

    private fun writeBytesToUsbPrinter(endpoint: String, bytes: ByteArray) {
        val usbManager = getSystemService(Context.USB_SERVICE) as? UsbManager
            ?: throw IOException("USB Host service is unavailable on this device")
        val device = findUsbDeviceByEndpoint(usbManager, endpoint)
            ?: throw IOException("USB printer ($endpoint) is not connected. Check OTG cable.")
        if (!usbManager.hasPermission(device)) {
            throw SecurityException("USB permission not granted for printer ($endpoint)")
        }
        val pair = findPrinterInterfaceAndEndpoint(device)
            ?: throw IOException("USB device does not expose a printable Bulk-OUT endpoint")
        val (usbInterface, outEndpoint) = pair
        val connection = usbManager.openDevice(device)
            ?: throw IOException("Could not open USB connection to printer")
        var claimed = false
        try {
            claimed = connection.claimInterface(usbInterface, true)
            if (!claimed) {
                throw IOException("Could not claim USB printer interface")
            }
            val chunkSize = 16 * 1024
            var offset = 0
            while (offset < bytes.size) {
                val len = minOf(chunkSize, bytes.size - offset)
                val chunk = if (offset == 0 && len == bytes.size) {
                    bytes
                } else {
                    bytes.copyOfRange(offset, offset + len)
                }
                val sent = connection.bulkTransfer(outEndpoint, chunk, chunk.size, 5000)
                if (sent <= 0) {
                    throw IOException("USB bulk transfer failed at byte $offset of ${bytes.size}")
                }
                offset += sent
            }
            // Brief drain pause so USB-to-serial bridge finishes forwarding cut command.
            Thread.sleep(150L)
        } finally {
            if (claimed) {
                try {
                    connection.releaseInterface(usbInterface)
                } catch (_: Exception) {}
            }
            connection.close()
        }
    }

    private fun verifyAndPrepareUpdateApk(source: File, expectedSha256: String): File {
        val temporaryRoot = cacheDir.canonicalPath + File.separator
        val apkFile = source.canonicalFile
        val updateRoot = File(filesDir, "kallah_update").canonicalPath + File.separator
        if ((!apkFile.path.startsWith(temporaryRoot) && !apkFile.path.startsWith(updateRoot)) ||
            !apkFile.isFile ||
            apkFile.length() <= 0L ||
            !apkFile.name.endsWith(".apk", ignoreCase = true)) {
            throw SecurityException("Update APK must be a non-empty file inside private update storage")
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
        val targetFile = File(shareRoot, apkFile.name)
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

// Android-managed network jobs; kept in the existing native file to preserve structure.
internal object PendingBillJobs {
    private const val JOB_ID = 93542
    private const val SAFETY_JOB_ID = 93543
    var jobActive = false
    var foregroundResumed = false
    private const val PREFS = "kallah_pending_sync"
    var uiChannel: MethodChannel? = null
        private set
    var headlessActive = false
        private set
    private val foregroundWaiters = mutableListOf<MethodChannel.Result>()
    var cancelHeadless: (() -> Unit)? = null
    val foregroundWaiting: Boolean get() = foregroundWaiters.isNotEmpty()
    fun attachUi(channel: MethodChannel) { uiChannel = channel }
    var uiDetached: (() -> Unit)? = null
    fun detachUi(channel: MethodChannel?) {
        if (uiChannel === channel) {
            uiChannel = null
            uiDetached?.invoke()
        }
    }
    fun waitForWorker(result: MethodChannel.Result) {
        if (headlessActive) {
            foregroundWaiters.add(result)
            cancelHeadless?.invoke()
        } else result.success(null)
    }
    fun workerStarted() { headlessActive = true }
    fun workerEnded() {
        headlessActive = false
        cancelHeadless = null
        val waiters = foregroundWaiters.toList()
        foregroundWaiters.clear()
        waiters.forEach { runCatching { it.success(null) } }
    }
    fun generation(context: Context): Long = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getLong("generation", 0)
    fun ensurePeriodicScheduled(context: Context) {
        try {
            val scheduler = context.getSystemService(Context.JOB_SCHEDULER_SERVICE) as JobScheduler
            if (scheduler.getPendingJob(SAFETY_JOB_ID) == null) {
                val safety = JobInfo.Builder(SAFETY_JOB_ID, ComponentName(context, PendingBillSyncJobService::class.java))
                    .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
                    .setPersisted(true)
                    .setPeriodic(15 * 60_000L)
                    .setBackoffCriteria(30_000L, JobInfo.BACKOFF_POLICY_EXPONENTIAL)
                    .build()
                scheduler.schedule(safety)
            }
        } catch (_: Exception) {
            // Best-effort periodic registration.
        }
    }
    fun schedule(context: Context): Boolean {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        prefs.edit().putLong("generation", generation(context) + 1).apply()
        val scheduler = context.getSystemService(Context.JOB_SCHEDULER_SERVICE) as JobScheduler
        // Covers a crash between SQLite commit and one-shot registration, and
        // a new commit racing with the previous job's completion acknowledgement.
        ensurePeriodicScheduled(context)
        // Preserve an existing network wait/backoff rather than replacing a running job.
        if (scheduler.getPendingJob(JOB_ID) != null) return true
        val job = JobInfo.Builder(JOB_ID, ComponentName(context, PendingBillSyncJobService::class.java))
            .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
            .setPersisted(true)
            .setMinimumLatency(5_000L) // Coalesce rapid bill saves and scheduler calls.
            .setBackoffCriteria(30_000L, JobInfo.BACKOFF_POLICY_EXPONENTIAL)
            .build()
        return scheduler.schedule(job) == JobScheduler.RESULT_SUCCESS
    }
}

class PendingBillSyncJobService : JobService() {
    private val handler = Handler(Looper.getMainLooper())
    private var engine: FlutterEngine? = null
    private var channel: MethodChannel? = null
    private var parameters: JobParameters? = null
    private var stopped = false
    private var running = false
    private var generation = 0L
    private val startupTimeout = Runnable { finish(true) }

    override fun onStartJob(params: JobParameters): Boolean {
        if (running || PendingBillJobs.jobActive || PendingBillJobs.headlessActive) {
            handler.post { jobFinished(params, true) }
            return true
        }
        PendingBillJobs.jobActive = true
        parameters = params
        stopped = false
        running = true
        generation = PendingBillJobs.generation(this)
        val ui = PendingBillJobs.uiChannel
        if (ui != null) {
            if (PendingBillJobs.foregroundResumed) {
                // Active foreground ControllingEngine owns immediate push + 2s peer pull.
                // Do not hold _backgroundRun and stall foreground UI polls.
                android.util.Log.i("KallahPendingSync", "deferred mode=foreground-active")
                finish(false)
                return true
            }
            PendingBillJobs.uiDetached = { finish(true) }
            android.util.Log.i("KallahPendingSync", "started mode=existing-engine")
            channel = ui
            dispatch()
            return true
        }
        try {
            PendingBillJobs.workerStarted()
            android.util.Log.i("KallahPendingSync", "started mode=headless")
            val loader = FlutterInjector.instance().flutterLoader()
            loader.startInitialization(applicationContext)
            loader.ensureInitializationComplete(applicationContext, null)
            val worker = FlutterEngine(applicationContext)
            engine = worker
            val bridge = MethodChannel(worker.dartExecutor.binaryMessenger, "kallah/pending_sync_worker")
            channel = bridge
            PendingBillJobs.cancelHeadless = { bridge.invokeMethod("stop", null) }
            bridge.setMethodCallHandler { call, result ->
                if (call.method == "ready") {
                    handler.removeCallbacks(startupTimeout)
                    result.success(null)
                    if (stopped || PendingBillJobs.foregroundWaiting) finish(true) else dispatch()
                } else result.notImplemented()
            }
            handler.postDelayed(startupTimeout, 45_000L)
            worker.dartExecutor.executeDartEntrypoint(
                DartExecutor.DartEntrypoint(loader.findAppBundlePath(), "kallahPendingBillsMain")
            )
        } catch (_: Exception) { finish(true) }
        return true
    }
    private fun dispatch() {
        channel?.invokeMethod("run", null, object : MethodChannel.Result {
            override fun success(result: Any?) { finish(result != true) }
            override fun error(code: String, message: String?, details: Any?) { finish(true) }
            override fun notImplemented() { finish(true) }
        }) ?: finish(true)
    }
    private fun finish(retry: Boolean) {
        if (!running) return
        running = false
        PendingBillJobs.jobActive = false
        PendingBillJobs.uiDetached = null
        android.util.Log.i("KallahPendingSync", "finished retry=$retry stopped=$stopped")
        handler.removeCallbacks(startupTimeout)
        val ownedEngine = engine
        engine = null
        channel = null
        if (ownedEngine != null) {
            ownedEngine.destroy()
            PendingBillJobs.workerEnded()
        } else if (PendingBillJobs.headlessActive) {
            // Engine construction failed before it could be assigned.
            PendingBillJobs.workerEnded()
        }
        val params = parameters
        parameters = null
        if (!stopped && params != null) {
            jobFinished(params, retry || generation != PendingBillJobs.generation(this))
        }
    }
    override fun onStopJob(params: JobParameters): Boolean {
        stopped = true
        android.util.Log.i("KallahPendingSync", "stopped; queue retained")
        // Let an in-flight refresh/receipt finish before releasing the UI gate.
        // Dart checks this cancellation at every subsequent sync boundary.
        channel?.invokeMethod("stop", null)
        return true
    }
}
