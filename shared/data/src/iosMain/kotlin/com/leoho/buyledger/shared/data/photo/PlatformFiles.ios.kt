package com.leoho.buyledger.shared.data.photo

import kotlin.time.Instant
import kotlinx.cinterop.ExperimentalForeignApi
import kotlinx.cinterop.alloc
import kotlinx.cinterop.memScoped
import kotlinx.cinterop.ptr
import kotlinx.io.IOException
import kotlinx.io.files.Path
import platform.posix.F_FULLFSYNC
import platform.posix.O_RDONLY
import platform.posix.close
import platform.posix.errno
import platform.posix.fcntl
import platform.posix.open
import platform.posix.stat

/**
 * 以 `stat` 讀取檔案最後修改的時間
 *
 * @param path 檔案的路徑
 * @return 最後修改的時間，含奈秒部分
 * @throws IOException 讀不到檔案資訊時
 */
@OptIn(ExperimentalForeignApi::class)
internal actual fun lastModified(path: Path): Instant = memScoped {
    val status = alloc<stat>()
    if (stat(path.toString(), status.ptr) != 0) throw IOException("讀不到檔案的修改時間：errno $errno")
    Instant.fromEpochSeconds(status.st_mtimespec.tv_sec, status.st_mtimespec.tv_nsec)
}

/**
 * 以 `F_FULLFSYNC` 寫入：Apple 平台的 `fsync` 只送到裝置的快取，斷電時仍會遺失
 *
 * @param path 要寫進儲存裝置的檔案或目錄
 * @throws IOException 打不開，或無法寫進儲存裝置時
 */
@OptIn(ExperimentalForeignApi::class)
internal actual fun synchronizeToStorage(path: Path) {
    val descriptor = open(path.toString(), O_RDONLY)
    if (descriptor < 0) throw IOException("打不開要同步的檔案：errno $errno")
    try {
        if (fcntl(descriptor, F_FULLFSYNC) != 0) throw IOException("檔案無法寫進儲存裝置：errno $errno")
    } finally {
        close(descriptor)
    }
}
