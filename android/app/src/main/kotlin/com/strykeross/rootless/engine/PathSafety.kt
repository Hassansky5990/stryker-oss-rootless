package com.strykeross.rootless.engine

import java.io.File

/**
 * Path helpers that keep every file operation inside the app-private directory.
 */
object PathSafety {

    fun requireUnder(base: File, candidate: File): File {
        val baseCanonical = base.canonicalFile
        val candidateCanonical = candidate.canonicalFile
        val basePrefix = baseCanonical.path.trimEnd(File.separatorChar) + File.separator
        require(
            candidateCanonical.path == baseCanonical.path ||
                candidateCanonical.path.startsWith(basePrefix),
        ) { "Path escapes the allowed directory" }
        return candidateCanonical
    }

    /**
     * Deletes the contents of [root] without following symlinks outside it.
     * The root directory itself is kept.
     */
    fun clearContents(root: File) {
        val canonicalRoot = root.canonicalFile
        val rootPrefix = canonicalRoot.path.trimEnd(File.separatorChar) + File.separator
        root.listFiles()?.forEach { child ->
            val canonicalChild = child.canonicalFile
            if (canonicalChild.path.startsWith(rootPrefix)) {
                if (child.isDirectory) clearContents(child)
                child.delete()
            } else {
                // A symlink pointing outside the workspace: remove the link itself.
                child.delete()
            }
        }
    }
}
