package com.leoho.buyledger.shared.data.photo

import java.io.File
import java.nio.channels.FileChannel
import java.nio.file.StandardOpenOption
import kotlin.time.Instant
import kotlinx.io.files.Path

/**
 * 以 [File.lastModified] 讀取檔案最後修改的時間
 *
 * @param path 要查詢的檔案
 * @return 最後修改的時間；檔案不存在或讀不到時不丟出例外，回傳 epoch 起點
 */
internal actual fun lastModified(path: Path): Instant =
    Instant.fromEpochMilliseconds(File(path.toString()).lastModified())

/**
 * 以 [FileChannel.force] 等檔案或目錄寫進儲存裝置
 *
 * @param path 要同步的檔案或目錄
 * @throws java.io.IOException 打不開，或無法寫進儲存裝置時
 */
internal actual fun synchronizeToStorage(path: Path) {
    // 以唯讀開啟，目錄才打得開
    FileChannel.open(File(path.toString()).toPath(), StandardOpenOption.READ).use { it.force(true) }
}
