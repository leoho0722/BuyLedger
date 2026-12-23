package com.leoho.buyledger.shared.data.photo

import java.io.File
import java.io.FileOutputStream
import kotlin.time.Instant
import kotlinx.io.files.Path

internal actual fun lastModified(path: Path): Instant =
    Instant.fromEpochMilliseconds(File(path.toString()).lastModified())

internal actual fun synchronizeToStorage(path: Path) {
    FileOutputStream(File(path.toString()), true).use { it.fd.sync() }
}
