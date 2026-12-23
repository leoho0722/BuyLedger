package com.leoho.buyledger.shared.data.photo

import java.io.File
import java.nio.channels.FileChannel
import java.nio.file.StandardOpenOption
import kotlin.time.Instant
import kotlinx.io.files.Path

internal actual fun lastModified(path: Path): Instant =
    Instant.fromEpochMilliseconds(File(path.toString()).lastModified())

internal actual fun synchronizeToStorage(path: Path) {
    // 以唯讀開啟，目錄才打得開
    FileChannel.open(File(path.toString()).toPath(), StandardOpenOption.READ).use { it.force(true) }
}
