package com.strykeross.rootless.engine

import android.os.Build
import java.io.File

data class EngineInfo(
    val id: String,
    val name: String,
    val available: Boolean,
    val status: String,
    val detail: String,
) {
    fun toMap(): Map<String, Any?> = mapOf(
        "id" to id,
        "name" to name,
        "available" to available,
        "status" to status,
        "detail" to detail,
    )
}

class EngineCapabilities(private val filesDir: File) {

    private val runtimeDir = File(filesDir, "runtime")
    private val rootfsDir = File(filesDir, "rootfs")
    private val vmDir = File(filesDir, "vm")
    private val workspaceDir = File(filesDir, "workspace")

    fun snapshot(): Map<String, Any?> = mapOf(
        "sdkInt" to Build.VERSION.SDK_INT,
        "abi" to (Build.SUPPORTED_ABIS.firstOrNull() ?: "unknown"),
        "deviceModel" to Build.MODEL,
        "manufacturer" to Build.MANUFACTURER,
        "androidVersion" to Build.VERSION.RELEASE,
        "freeBytes" to filesDir.usableSpace,
        "totalBytes" to filesDir.totalSpace,
        "workspacePath" to workspaceDir.absolutePath,
        "engines" to engines().associate { it.id to it.toMap() },
    )

    fun engines(): List<EngineInfo> {
        val proot = File(runtimeDir, "proot")
        val qemu = File(runtimeDir, "qemu-system-aarch64")
        val kernel = File(vmDir, "kernel")
        val disk = File(vmDir, "disk.img")
        return listOf(
            EngineInfo(
                id = "sandbox",
                name = "App sandbox",
                available = true,
                status = "ready",
                detail = "Runs allowlisted binaries as the app user inside the private workspace.",
            ),
            EngineInfo(
                id = "proot",
                name = "proot userland",
                available = proot.isFile && proot.canExecute() && rootfsDir.isDirectory,
                status = "optional",
                detail = "Add runtime/proot and a rootfs directory to enable a Linux userland.",
            ),
            EngineInfo(
                id = "qemu",
                name = "QEMU virtual machine",
                available = qemu.isFile && qemu.canExecute() && kernel.isFile && disk.isFile,
                status = "optional",
                detail = "Add runtime/qemu-system-aarch64, vm/kernel and vm/disk.img to boot a VM.",
            ),
        )
    }
}
