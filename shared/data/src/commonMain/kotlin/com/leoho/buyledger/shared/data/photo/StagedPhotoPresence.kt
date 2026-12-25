package com.leoho.buyledger.shared.data.photo

import com.leoho.buyledger.shared.data.LedgerStorageLocation
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.withContext
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem

/** 詢問照片的暫存檔是否還在，還原表單草稿時使用 */
public fun interface StagedPhotoPresence {

    /**
     * 暫存檔是否還可以寫入訂單
     *
     * @param path 暫存檔路徑
     * @return 檔案還在時是 `true`；不是直接放在 [LedgerStorageLocation.photoStagingDirectory] 的檔案寫入時會失敗，所以是 `false`
     */
    public suspend fun exists(path: String): Boolean
}

/**
 * 建立詢問檔案系統的 [StagedPhotoPresence]
 *
 * @param location 暫存檔所在的位置
 * @param dispatcher 執行檔案操作的派送器
 * @return 新的 [StagedPhotoPresence]
 */
public fun makeStagedPhotoPresence(
    location: LedgerStorageLocation,
    dispatcher: CoroutineDispatcher,
): StagedPhotoPresence {
    val stagingDirectory = Path(location.photoStagingDirectory)
    return StagedPhotoPresence { path ->
        val file = Path(path)
        file.parent == stagingDirectory && withContext(dispatcher) { SystemFileSystem.exists(file) }
    }
}
