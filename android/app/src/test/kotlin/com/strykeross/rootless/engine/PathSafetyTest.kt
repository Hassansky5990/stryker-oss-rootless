package com.strykeross.rootless.engine

import java.io.File
import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

class PathSafetyTest {

    @get:Rule
    val temp = TemporaryFolder()

    @Test
    fun allowsFilesInsideTheBaseDirectory() {
        val base = temp.newFolder("base")
        val child = File(base, "a/b.txt").apply {
            parentFile?.mkdirs()
            writeText("x")
        }
        assertEquals(child.canonicalFile, PathSafety.requireUnder(base, child))
    }

    @Test(expected = IllegalArgumentException::class)
    fun rejectsFilesOutsideTheBaseDirectory() {
        val base = temp.newFolder("base")
        val outside = temp.newFile("outside.txt")
        PathSafety.requireUnder(base, outside)
    }

    @Test
    fun clearsContentsWithoutFollowingSymlinks() {
        val base = temp.newFolder("base")
        File(base, "inner").mkdirs()
        File(base, "inner/file.txt").writeText("x")
        val outside = temp.newFile("outside.txt").apply { writeText("keep") }
        try {
            java.nio.file.Files.createSymbolicLink(File(base, "link").toPath(), outside.toPath())
        } catch (_: Exception) {
            // Symlinks are not supported on every filesystem; the rest still applies.
        }
        PathSafety.clearContents(base)
        assertEquals(0, base.listFiles()?.size ?: 0)
        assertTrue(outside.exists())
    }
}
