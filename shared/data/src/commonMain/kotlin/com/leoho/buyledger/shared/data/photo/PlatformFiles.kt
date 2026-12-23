package com.leoho.buyledger.shared.data.photo

import kotlin.time.Instant
import kotlinx.io.files.Path

/** 檔案最後修改的時間 */
internal expect fun lastModified(path: Path): Instant

/**
 * 等 [path] 真的寫進儲存裝置
 *
 * 檔案是它的內容，只關閉檔案時斷電可能留下空的檔案；目錄是裡面有哪些檔案，搬移之後斷電可能回到原處
 */
internal expect fun synchronizeToStorage(path: Path)
