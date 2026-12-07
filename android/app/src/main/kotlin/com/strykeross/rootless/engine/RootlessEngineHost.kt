package com.strykeross.rootless.engine

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.ConcurrentLinkedQueue
import java.util.concurrent.Executors

/**
 * Single bridge between Flutter and the rootless Android engine.
 * Every operation runs as the app UID; this class never invokes `su`.
 */
class RootlessEngineHost(context: Context, messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler, EventChannel.StreamHandler {

    companion object {
        const val METHOD_CHANNEL = "com.strykeross.rootless/engine"
        const val EVENT_CHANNEL = "com.strykeross.rootless/execution"
        private const val WORKSPACE = "workspace"
        private const val RUNTIME = "runtime"
    }

    private val appContext = context.applicationContext
    private val filesDir = appContext.filesDir
    private val mainHandler = Handler(Looper.getMainLooper())
    private val io = Executors.newFixedThreadPool(16)
    private val methodChannel = MethodChannel(messenger, METHOD_CHANNEL)
    private val eventChannel = EventChannel(messenger, EVENT_CHANNEL)
    private val capabilities = EngineCapabilities(filesDir)
    private val networkProbe = NetworkProbe(io)
    private val pendingEvents = ConcurrentLinkedQueue<Map<String, Any?>>()
    private val execution = ExecutionRepository(filesDir, io, mainHandler) { event ->
        val sink = events
        if (sink == null) {
            if (pendingEvents.size < 256) pendingEvents.add(event)
        } else {
            sink.success(event)
        }
    }

    @Volatile
    private var events: EventChannel.EventSink? = null

    fun register() {
        methodChannel.setMethodCallHandler(this)
        eventChannel.setStreamHandler(this)
        prepareWorkspace()
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
        this.events = events
        while (true) {
            val event = pendingEvents.poll() ?: break
            events?.success(event)
        }
    }

    override fun onCancel(arguments: Any?) {
        events = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "getCapabilities" -> result.success(capabilities.snapshot())
                "execute" -> {
                    val id = call.argument<String>("id")
                        ?: throw IllegalArgumentException("id is required")
                    val command = call.argument<String>("command")
                        ?: throw IllegalArgumentException("command is required")
                    val arguments = call.argument<List<String>>("arguments") ?: emptyList()
                    val engine = call.argument<String>("engine") ?: "sandbox"
                    val timeout = call.argument<Int>("timeoutSeconds") ?: 60
                    execution.execute(id, command, arguments, engine, timeout, result)
                }
                "stopExecution" -> {
                    val id = call.argument<String>("id")
                        ?: throw IllegalArgumentException("id is required")
                    result.success(execution.stop(id))
                }
                "discoverHosts" -> {
                    val cidr = call.argument<String>("cidr")
                        ?: throw IllegalArgumentException("cidr is required")
                    val timeout = (call.argument<Int>("timeoutMs") ?: 700).coerceIn(100, 2000)
                    io.execute {
                        try {
                            val hosts = networkProbe.discover(cidr, timeout)
                            mainHandler.post { result.success(mapOf("hosts" to hosts)) }
                        } catch (error: Exception) {
                            respondError(result, error, "Host discovery failed")
                        }
                    }
                }
                "probePorts" -> {
                    val host = call.argument<String>("host")
                        ?: throw IllegalArgumentException("host is required")
                    val ports = call.argument<List<Int>>("ports") ?: emptyList()
                    val timeout = (call.argument<Int>("timeoutMs") ?: 1000).coerceIn(100, 3000)
                    io.execute {
                        try {
                            val results = networkProbe.probePorts(host, ports, timeout)
                            mainHandler.post { result.success(mapOf("results" to results)) }
                        } catch (error: Exception) {
                            respondError(result, error, "Port scan failed")
                        }
                    }
                }
                "prepareWorkspace" -> result.success(prepareWorkspace())
                "resetWorkspace" -> {
                    resetWorkspace()
                    result.success(null)
                }
                "openExternalUrl" -> result.success(openExternalUrl(call.argument<String>("url")))
                else -> result.notImplemented()
            }
        } catch (error: IllegalArgumentException) {
            result.error("INVALID_ARGUMENT", error.message, null)
        } catch (error: SecurityException) {
            result.error("DENIED", error.message, null)
        } catch (error: Exception) {
            result.error("FAILED", error.message ?: "Operation failed", null)
        }
    }

    private fun respondError(result: MethodChannel.Result, error: Exception, fallback: String) {
        val code = if (error is IllegalArgumentException) "INVALID_ARGUMENT" else "FAILED"
        mainHandler.post { result.error(code, error.message ?: fallback, null) }
    }

    private fun prepareWorkspace(): Map<String, Any?> {
        val workspace = File(filesDir, WORKSPACE)
        val directories = listOf(
            File(workspace, "bin"),
            File(workspace, "output"),
            File(filesDir, RUNTIME),
        )
        directories.forEach { if (!it.exists()) it.mkdirs() }
        return mapOf(
            "workspacePath" to workspace.absolutePath,
            "directories" to directories.map { it.absolutePath },
        )
    }

    private fun resetWorkspace() {
        val workspace = File(filesDir, WORKSPACE)
        if (workspace.exists()) PathSafety.clearContents(workspace)
        File(workspace, "bin").mkdirs()
        File(workspace, "output").mkdirs()
    }

    private fun openExternalUrl(url: String?): Boolean {
        if (url == null) throw IllegalArgumentException("url is required")
        val uri = Uri.parse(url)
        require(uri.scheme == "https") { "Only https URLs are supported" }
        val intent = Intent(Intent.ACTION_VIEW, uri).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        if (intent.resolveActivity(appContext.packageManager) == null) return false
        appContext.startActivity(intent)
        return true
    }
}
