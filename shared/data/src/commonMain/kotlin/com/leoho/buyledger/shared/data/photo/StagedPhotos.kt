package com.leoho.buyledger.shared.data.photo

import com.leoho.buyledger.shared.data.LedgerStorageLocation
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.withContext
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem

/** 照片的暫存檔：還原表單草稿時詢問還在不在，不會存檔時刪除 */
public interface StagedPhotos {

    /**
     * 暫存檔是否還可以寫入訂單
     *
     * @param path 暫存檔路徑
     * @return 檔案還在時是 `true`；不是直接放在 [LedgerStorageLocation.photoStagingDirectory] 的檔案寫入時會失敗，所以是 `false`
     */
    public suspend fun exists(path: String): Boolean

    /**
     * 刪除不會存檔的暫存檔；已經不在的不處理，刪不掉的留給開啟資料庫之後的定期清理
     *
     * @param paths 暫存檔路徑
     * @throws IllegalArgumentException 有任何一個不是直接放在 [LedgerStorageLocation.photoStagingDirectory] 時，這時沒有刪除任何檔案
     */
    public suspend fun discard(paths: List<String>)
}

/**
 * 建立讀寫檔案系統的 [StagedPhotos]
 *
 * @param location 暫存檔所在的位置
 * @param dispatcher 執行檔案操作的派送器
 * @return 新的 [StagedPhotos]
 */
public fun makeStagedPhotos(location: LedgerStorageLocation, dispatcher: CoroutineDispatcher): StagedPhotos =
    FileStagedPhotos(Path(location.photoStagingDirectory), dispatcher)

/**
 * 檔案系統裡的暫存檔
 *
 * @property directory 平台放暫存檔的目錄
 * @property dispatcher 執行檔案操作的派送器
 */
private class FileStagedPhotos(
    private val directory: Path,
    private val dispatcher: CoroutineDispatcher,
) : StagedPhotos {

    /**
     * 暫存檔是否還在暫存目錄
     *
     * @param path 暫存檔路徑
     * @return 直接放在 [directory] 而且還在時是 `true`
     */
    override suspend fun exists(path: String): Boolean {
        val file = Path(path)
        return file.parent == directory && withContext(dispatcher) { SystemFileSystem.exists(file) }
    }

    /**
     * 刪除暫存目錄裡的檔案
     *
     * @param paths 暫存檔路徑
     * @throws IllegalArgumentException 有任何一個不是直接放在 [directory] 時
     */
    override suspend fun discard(paths: List<String>) {
        val files = paths.map(::Path)
        // 已保存的照片不可以從這裡刪掉
        require(files.all { it.parent == directory }) { "要刪除的照片不在暫存目錄" }
        withContext(dispatcher) { files.forEach(::deleteQuietly) }
    }
}
