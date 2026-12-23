package com.leoho.buyledger.shared.data.photo

import kotlin.time.Instant
import kotlinx.io.files.Path

/** 檔案最後修改的時間 */
internal expect fun lastModified(path: Path): Instant

/** 等檔案的內容真的寫進儲存裝置；只關閉檔案時，斷電可能留下空的檔案 */
internal expect fun synchronizeToStorage(path: Path)
