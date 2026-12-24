package com.leoho.buyledger.shared.data.photo

import kotlin.time.Instant
import kotlinx.io.files.Path

/**
 * 讀取檔案最後修改的時間
 *
 * @param path 檔案路徑
 * @return 最後修改的時間；Android 讀不到時是 epoch 起點
 * @throws kotlinx.io.IOException iOS 讀不到時
 */
internal expect fun lastModified(path: Path): Instant

/**
 * 等檔案或目錄真的寫進儲存裝置
 *
 * 檔案是它的內容，只關閉檔案時斷電可能留下空的檔案；目錄是裡面有哪些檔案，搬移之後斷電可能回到原處
 *
 * @param path 要同步的檔案或目錄
 * @throws kotlinx.io.IOException 打不開，或無法寫進儲存裝置時
 */
internal expect fun synchronizeToStorage(path: Path)
