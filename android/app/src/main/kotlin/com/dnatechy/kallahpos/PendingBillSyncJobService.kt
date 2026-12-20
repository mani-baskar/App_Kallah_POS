package com.dnatechy.kallahpos

import android.app.job.JobInfo
import android.app.job.JobParameters
import android.app.job.JobScheduler
import android.app.job.JobService
import android.content.ComponentName
import android.content.Context
import android.os.Build
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.FlutterInjector
import io.flutter.plugin.common.MethodChannel

internal object PendingBillJobs {
    // Android's platform TLS stack can build intermediate chains missing in
    // the Dart client. Never replace the trust manager or hostname verifier.
    fun bindSnapshotUpload(engine: FlutterEngine) {
        MethodChannel(engine.dartExecutor.binaryMessenger, "kallah/snapshot_tls")
            .setMethodCallHandler { call, result ->
                if (call.method != "put") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val data = call.argument<ByteArray>("bytes")
                val url = call.argument<String>("url")
                val type = call.argument<String>("type")
                if (data == null || url == null || type == null) {
                    result.error("INVALID_UPLOAD", null, null)
                    return@setMethodCallHandler
                }
                Thread {
                    val code = try {
                        val uri = java.net.URI(url)
                        require(uri.scheme == "https" && uri.port in listOf(-1, 443) &&
                            uri.userInfo == null && uri.host.endsWith(".r2.cloudflarestorage.com") &&
                            uri.path.contains("/device-db-snapshots/"))
                        val conn = uri.toURL().openConnection() as javax.net.ssl.HttpsURLConnection
                        try {
                            conn.instanceFollowRedirects = false
                            conn.connectTimeout = 12000
                            conn.readTimeout = 30000
                            conn.requestMethod = "PUT"
                            conn.doOutput = true
                            conn.setRequestProperty("Content-Type", type)
                            conn.setFixedLengthStreamingMode(data.size)
                            conn.outputStream.use { it.write(data) }
                            conn.responseCode
                        } finally {
                            conn.disconnect()
                        }
                    } catch (error: Exception) {
                        // Never log a signed URL, path, payload or exception message.
                        val kind = when (error) {
                            is java.net.UnknownHostException -> "DNS"
                            is javax.net.ssl.SSLException -> "TLS"
                            is java.net.SocketTimeoutException -> "TIMEOUT"
                            is java.net.ConnectException -> "CONNECT"
                            is java.net.SocketException -> "SOCKET"
                            else -> "IO"
                        }
                        android.util.Log.w("KallahSnapshot", "Upload interrupted: $kind")
                        -1
                    }
                    Handler(Looper.getMainLooper()).post { result.success(code) }
                }.start()
            }
    }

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
    fun request(context: Context, mode: String): Boolean {
        val scheduler = context.getSystemService(Context.JOB_SCHEDULER_SERVICE) as JobScheduler
        val id = when(mode) { "pull" -> 93544; "push" -> 93545; "refresh" -> 93546; else -> return false }
        if (scheduler.getPendingJob(id) != null) return true
        val job = JobInfo.Builder(id, ComponentName(context, PendingBillSyncJobService::class.java))
            .setRequiredNetworkType(JobInfo.NETWORK_TYPE_ANY)
            .setExtras(android.os.PersistableBundle().apply { putString("mode",mode) })
            .setMinimumLatency(0L)
            .setBackoffCriteria(30_000L, JobInfo.BACKOFF_POLICY_EXPONENTIAL)
            .build()
        return scheduler.schedule(job) == JobScheduler.RESULT_SUCCESS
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
            .setBackoffCriteria(15_000L, JobInfo.BACKOFF_POLICY_LINEAR)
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
        // Acknowledge JobScheduler before touching preferences or loading Flutter.
        handler.post {
            if (parameters === params && running && !stopped) {
                try { startPass(params) } catch (_: Exception) { finish(true) }
            }
        }
        return true
    }

    private fun startPass(params: JobParameters) {
        generation = PendingBillJobs.generation(this)
        val ui = PendingBillJobs.uiChannel
        if (ui != null) {
            if (PendingBillJobs.foregroundResumed && params.extras.getString("mode") == null) {
                // Active foreground ControllingEngine owns immediate push + 2s peer pull.
                // Do not hold _backgroundRun and stall foreground UI polls.
                android.util.Log.i("KallahPendingSync", "deferred mode=foreground-active")
                finish(false)
                return
            }
            PendingBillJobs.uiDetached = { finish(true) }
            android.util.Log.i("KallahPendingSync", "started mode=existing-engine")
            channel = ui
            dispatch()
            return
        }
        PendingBillJobs.workerStarted()
        handler.postDelayed(startupTimeout, 45_000L)
        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(applicationContext)
        loader.ensureInitializationCompleteAsync(applicationContext, null, handler) {
            if (parameters !== params || !running) return@ensureInitializationCompleteAsync
            if (stopped || PendingBillJobs.foregroundWaiting || PendingBillJobs.uiChannel != null) {
                finish(true)
                return@ensureInitializationCompleteAsync
            }
            try {
                android.util.Log.i("KallahPendingSync", "started mode=headless")
                val worker = FlutterEngine(applicationContext)
                engine = worker
                PendingBillJobs.bindSnapshotUpload(worker)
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
                worker.dartExecutor.executeDartEntrypoint(
                    DartExecutor.DartEntrypoint(loader.findAppBundlePath(), "kallahPendingBillsMain")
                )
            } catch (_: Exception) { finish(true) }
        }
    }

    private fun dispatch() {
        val owner = parameters
        val mode = parameters?.extras?.getString("mode") ?: "refresh"
        android.util.Log.i("KallahPendingSync", "dispatch mode=$mode")
        SyncNotification.show(this, "Working · $mode")
        channel?.invokeMethod("run", mode, object : MethodChannel.Result {
            override fun success(result: Any?) {
                if (parameters !== owner) return
                if (result == null) {
                    SyncNotification.clear(this@PendingBillSyncJobService)
                    finish(false)
                    return
                }
                val ok = result == true
                SyncNotification.show(this@PendingBillSyncJobService,
                    if (ok) "Last $mode check completed" else "Pending · will retry")
                finish(!ok)
            }
            override fun error(code: String, message: String?, details: Any?) { if (parameters === owner) finish(true) }
            override fun notImplemented() { if (parameters === owner) finish(true) }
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
        if (parameters?.jobId != params.jobId) return true
        stopped = true
        android.util.Log.i("KallahPendingSync", "stopped; queue retained")
        // Let an in-flight refresh/receipt finish before releasing the UI gate.
        // Dart checks this cancellation at every subsequent sync boundary.
        if (channel == null) {
            // No Dart work exists yet. A late loader callback checks ownership.
            finish(true)
        } else {
            channel?.invokeMethod("stop", null)
        }
        return true
    }
}
