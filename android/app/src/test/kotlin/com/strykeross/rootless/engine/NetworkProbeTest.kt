package com.strykeross.rootless.engine

import java.util.concurrent.Executors
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Test

class NetworkProbeTest {

    private val pool = Executors.newFixedThreadPool(2)
    private val probe = NetworkProbe(pool)

    @After
    fun tearDown() {
        pool.shutdownNow()
    }

    @Test
    fun cidr24Contains254UsableHosts() {
        val hosts = probe.parseCidr("192.168.1.0/24")
        assertEquals(254, hosts.size)
        assertEquals("192.168.1.1", intToIp(hosts.first()))
        assertEquals("192.168.1.254", intToIp(hosts.last()))
    }

    @Test
    fun cidr25Contains126UsableHosts() {
        assertEquals(126, probe.parseCidr("10.0.0.0/25").size)
    }

    @Test(expected = IllegalArgumentException::class)
    fun rejectsRangesLargerThan254Hosts() {
        probe.parseCidr("10.0.0.0/23")
    }

    @Test(expected = IllegalArgumentException::class)
    fun rejectsHostBitsInTheBaseAddress() {
        probe.parseCidr("10.0.0.1/24")
    }

    private fun intToIp(value: Long): String = listOf(24, 16, 8, 0)
        .joinToString(".") { shift -> ((value shr shift) and 0xff).toString() }
}
