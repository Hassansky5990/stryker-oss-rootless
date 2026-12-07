package com.strykeross.rootless.engine

import java.net.Inet4Address
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.Socket
import java.util.concurrent.Callable
import java.util.concurrent.ExecutorService
import java.util.concurrent.TimeUnit
import kotlin.math.max

class NetworkProbe(private val pool: ExecutorService) {

    companion object {
        private const val MAX_HOSTS = 254
        private const val MAX_PORTS = 100
        private val HOST_PATTERN = Regex("^[A-Za-z0-9]([A-Za-z0-9.-]{0,251}[A-Za-z0-9])?$")
        private val FALLBACK_PORTS = intArrayOf(80, 443, 22, 445)
        private val SERVICES = mapOf(
            21 to "ftp",
            22 to "ssh",
            23 to "telnet",
            25 to "smtp",
            53 to "domain",
            80 to "http",
            110 to "pop3",
            143 to "imap",
            443 to "https",
            445 to "microsoft-ds",
            3306 to "mysql",
            3389 to "rdp",
            5432 to "postgresql",
            6379 to "redis",
            8080 to "http-alt",
            8443 to "https-alt",
        )
    }

    fun discover(cidr: String, timeoutMs: Int): List<Map<String, Any?>> {
        val addresses = parseCidr(cidr)
        val tasks = addresses.map { address ->
            Callable<Map<String, Any?>?> {
                val host = intToIp(address)
                val started = System.nanoTime()
                val reachable = isReachable(host, timeoutMs)
                if (!reachable) {
                    null
                } else {
                    mapOf(
                        "address" to host,
                        "hostName" to runCatching { InetAddress.getByName(host).canonicalHostName }.getOrNull()
                            ?.takeIf { it != host && !it.startsWith("localhost") },
                        "latencyMs" to ((System.nanoTime() - started) / 1_000_000).toInt(),
                        "reachable" to true,
                    )
                }
            }
        }
        val futures = pool.invokeAll(tasks, timeoutMs * 6L + 2_000L, TimeUnit.MILLISECONDS)
        return futures.mapNotNull { future ->
            if (future.isCancelled) {
                null
            } else {
                runCatching { future.get() }.getOrNull()
            }
        }.sortedBy { it["address"] as String }
    }

    fun probePorts(host: String, ports: List<Int>, timeoutMs: Int): List<Map<String, Any?>> {
        require(host.length <= 253 && HOST_PATTERN.matches(host)) { "Invalid host" }
        require(ports.isNotEmpty() && ports.size <= MAX_PORTS) { "Provide 1 to $MAX_PORTS ports" }
        require(ports.all { it in 1..65535 }) { "Ports must be between 1 and 65535" }
        val tasks = ports.distinct().sorted().map { port ->
            Callable {
                val started = System.nanoTime()
                val open = try {
                    Socket().use { socket ->
                        socket.connect(InetSocketAddress(host, port), timeoutMs)
                        true
                    }
                } catch (_: Exception) {
                    false
                }
                mapOf(
                    "host" to host,
                    "port" to port,
                    "open" to open,
                    "latencyMs" to if (open) ((System.nanoTime() - started) / 1_000_000).toInt() else null,
                    "service" to if (open) SERVICES[port] else null,
                )
            }
        }
        val futures = pool.invokeAll(tasks, timeoutMs.toLong() + 5_000L, TimeUnit.MILLISECONDS)
        return futures.mapNotNull { future ->
            if (future.isCancelled) null else runCatching { future.get() }.getOrNull()
        }
    }

    private fun isReachable(host: String, timeoutMs: Int): Boolean {
        val address = InetAddress.getByName(host)
        if (address.isReachable(max(100, timeoutMs))) return true
        for (port in FALLBACK_PORTS) {
            try {
                Socket().use { socket ->
                    socket.connect(InetSocketAddress(address, port), timeoutMs)
                    return true
                }
            } catch (_: Exception) {
                // Try the next fallback port.
            }
        }
        return false
    }

    internal fun parseCidr(cidr: String): List<Long> {
        val parts = cidr.split('/')
        require(parts.size == 2) { "Use CIDR notation" }
        val base = InetAddress.getByName(parts[0])
        require(base is Inet4Address) { "Only IPv4 is supported" }
        val prefix = parts[1].toIntOrNull() ?: throw IllegalArgumentException("Invalid prefix")
        require(prefix in 24..32) { "Use /24 or smaller ranges (max 254 hosts)" }
        val address = ipToLong(base)
        val mask = if (prefix == 0) 0L else (0xffffffffL shl (32 - prefix)) and 0xffffffffL
        require(address and mask == address) { "Use the network address as the CIDR base" }
        val network = address and mask
        val broadcast = network or (mask.inv() and 0xffffffffL)
        val first = if (prefix <= 30) network + 1 else network
        val last = if (prefix <= 30) broadcast - 1 else broadcast
        val count = last - first + 1
        require(count in 1..MAX_HOSTS.toLong()) { "Range must contain at most $MAX_HOSTS hosts" }
        return (first..last).toList()
    }

    private fun ipToLong(address: InetAddress): Long =
        address.address.fold(0L) { acc, byte -> (acc shl 8) or (byte.toLong() and 0xff) }

    private fun intToIp(value: Long): String = listOf(24, 16, 8, 0)
        .joinToString(".") { shift -> ((value shr shift) and 0xff).toString() }
}
