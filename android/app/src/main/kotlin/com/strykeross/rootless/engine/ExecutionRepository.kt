package com.strykeross.rootless.engine

import android.os.Handler
import android.os.SystemClock
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.ExecutorService
import java.util.concurrent.TimeUnit

/**
 * Runs commands as the app UID. It never calls `su` and never uses a shell.
 */
class ExecutionRepository(
    private val filesDir: File,
    private val io: ExecutorService,
    private val mainHandler: Handler,
    private val emit: (Map<String, Any?>) -> Unit,
) {
    companion object {
        private const val MAX_OUTPUT = 256_000
        private const val MAX_ARGUMENTS = 64
        private const val MAX_ARGUMENT_LENGTH = 1024
        private const val MAX_COMMAND_LENGTH = 256
        private val SANDBOX_ALLOWLIST = setOf(
            "echo", "pwd", "ls", "cat", "date", "id", "env", "uname", "ip",
            "ping", "which", "stat", "df", "du", "whoami", "printenv", "getprop", "ps",
        )
    }

    private val workspace = File(filesDir, "workspace")
    private val runtime = File(filesDir, "runtime")
    private val rootfs = File(filesDir, "rootfs")
    private val vm = File(filesDir, "vm")
    private val active = ConcurrentHashMap<String, Process>()
    private val runningIds = ConcurrentHashMap.newKeySet<String>()
    private val stopped = ConcurrentHashMap.newKeySet<String>()

    fun execute(
        id: String,
        command: String,
        arguments: List<String>,
        engine: String,
        timeoutSeconds: Int,
        result: MethodChannel.Result,
    ) {
        require(id.isNotBlank() && id.length <= 128) { "Invalid execution id" }
        require(command.isNotBlank() && command.length <= MAX_COMMAND_LENGTH) { "Invalid command" }
        require(arguments.size <= MAX_ARGUMENTS) { "Too many arguments" }
        require(arguments.all { it.length <= MAX_ARGUMENT_LENGTH }) { "Argument is too long" }
        require(engine in setOf("sandbox", "proot", "qemu")) { "Unknown engine" }
        require(runningIds.add(id)) { "Execution id is already running" }
        val timeout = timeoutSeconds.coerceIn(1, 300)

        io.execute {
            val started = SystemClock.elapsedRealtime()
            val output = StringBuilder()
            var exitCode = -1
            var process: Process? = null
            try {
                val commandLine = resolve(engine, command, arguments)
                val builder = ProcessBuilder(commandLine)
                    .directory(workspace)
                    .redirectErrorStream(true)
                builder.environment().apply {
                    clear()
                    put("HOME", workspace.absolutePath)
                    put("TMPDIR", workspace.absolutePath)
                    put("PATH", "/system/bin:/system/xbin")
                    put("LANG", "C.UTF-8")
                }
                val startedProcess = builder.start()
                process = startedProcess
                active[id] = startedProcess
                emitEvent(id, "status", "started\n", null)

                val readerThread = Thread {
                    try {
                        startedProcess.inputStream.bufferedReader().use { reader ->
                            val buffer = CharArray(4096)
                            while (true) {
                                val read = reader.read(buffer)
                                if (read < 0) break
                                val text = String(buffer, 0, read)
                                if (output.length < MAX_OUTPUT) {
                                    output.append(text.take(MAX_OUTPUT - output.length))
                                }
                                emitEvent(id, "stdout", text, null)
                            }
                        }
                    } catch (_: IOException) {
                        // The process was destroyed; nothing left to read.
                    }
                }.apply {
                    isDaemon = true
                    start()
                }

                val finished = startedProcess.waitFor(timeout.toLong(), TimeUnit.SECONDS)
                val wasStopped = stopped.remove(id)
                if (!finished) {
                    startedProcess.destroyForcibly()
                    startedProcess.waitFor()
                }
                readerThread.join(1_500)
                exitCode = when {
                    wasStopped -> 130
                    finished -> startedProcess.exitValue()
                    else -> 124
                }
                emitEvent(id, "status", if (exitCode == 0) "completed\n" else "failed\n", exitCode)
                postResult(
                    result,
                    mapOf(
                        "id" to id,
                        "exitCode" to exitCode,
                        "output" to output.toString(),
                        "durationMs" to (SystemClock.elapsedRealtime() - started).toInt(),
                        "engine" to engine,
                    ),
                )
            } catch (error: Exception) {
                emitEvent(id, "status", "failed\n", -1)
                val code = when (error) {
                    is IllegalArgumentException -> "INVALID_ARGUMENT"
                    is IllegalStateException -> "UNAVAILABLE"
                    else -> "FAILED"
                }
                postError(result, code, error.message ?: "Execution failed")
            } finally {
                active.remove(id)
                runningIds.remove(id)
                stopped.remove(id)
                process?.destroy()
            }
        }
    }

    fun stop(id: String): Boolean {
        val process = active[id] ?: return false
        stopped.add(id)
        process.destroy()
        process.destroyForcibly()
        return true
    }

    private fun resolve(engine: String, command: String, arguments: List<String>): List<String> {
        return when (engine) {
            "sandbox" -> listOf(resolveSandboxBinary(command)) + arguments
            "proot" -> {
                val proot = File(runtime, "proot")
                if (!proot.isFile || !proot.canExecute()) {
                    throw IllegalStateException("proot engine is not installed")
                }
                if (!rootfs.isDirectory) {
                    throw IllegalStateException("proot rootfs is missing")
                }
                require(!command.contains('/') && !command.contains("..")) { "Invalid command" }
                listOf(
                    proot.absolutePath,
                    "--rootfs=${rootfs.absolutePath}",
                    "--bind=${workspace.absolutePath}:/workspace",
                    "-w",
                    "/workspace",
                    command,
                ) + arguments
            }
            "qemu" -> {
                val qemu = File(runtime, "qemu-system-aarch64")
                val kernel = File(vm, "kernel")
                val disk = File(vm, "disk.img")
                if (!qemu.isFile || !qemu.canExecute() || !kernel.isFile || !disk.isFile) {
                    throw IllegalStateException("QEMU engine is not configured")
                }
                // QEMU boots the configured VM and streams its serial console.
                listOf(
                    qemu.absolutePath,
                    "-M", "virt",
                    "-cpu", "max",
                    "-m", "1024",
                    "-kernel", kernel.absolutePath,
                    "-drive", "file=${disk.absolutePath},if=virtio,format=raw",
                    "-append", "console=ttyAMA0 root=/dev/vda rw",
                    "-nographic",
                    "-no-reboot",
                )
            }
            else -> throw IllegalArgumentException("Unknown engine")
        }
    }

    private fun resolveSandboxBinary(command: String): String {
        require(!command.contains('/') && !command.contains("..")) { "Command must be a binary name" }
        if (command !in SANDBOX_ALLOWLIST) {
            val local = PathSafety.requireUnder(workspace, File(workspace, "bin/$command"))
            require(local.isFile && local.canExecute()) { "Command is not allowed" }
            return local.absolutePath
        }
        val candidates = listOf(
            "/system/bin/$command",
            "/system/xbin/$command",
            "/vendor/bin/$command",
        )
        return candidates.firstOrNull { File(it).canExecute() }
            ?: throw IllegalStateException("Binary $command is not available on this device")
    }

    private fun emitEvent(id: String, stream: String, text: String, exitCode: Int?) {
        val event = mapOf(
            "id" to id,
            "stream" to stream,
            "text" to text,
            "exitCode" to exitCode,
            "timestamp" to System.currentTimeMillis(),
        )
        mainHandler.post { emit(event) }
    }

    private fun postResult(result: MethodChannel.Result, value: Any?) {
        mainHandler.post { result.success(value) }
    }

    private fun postError(result: MethodChannel.Result, code: String, message: String) {
        mainHandler.post { result.error(code, message, null) }
    }
}
