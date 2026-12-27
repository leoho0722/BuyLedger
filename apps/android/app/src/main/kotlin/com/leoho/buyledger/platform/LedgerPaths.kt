package com.leoho.buyledger.platform

import com.leoho.buyledger.shared.bridge.SharedConfiguration
import com.leoho.buyledger.shared.data.LedgerStorageLocation
import java.io.File

/**
 * 帳本在 App 私有儲存空間的位置；需要路徑的地方都從這裡取得，不各自組字串
 *
 * @param filesDirectory App 的 `filesDir`
 */
class LedgerPaths(filesDirectory: File) {

    /** 資料庫的目錄，只放帳本的檔案：移開帳本時整個目錄一起改名，其他檔案放在這裡會跟著被移走 */
    val databaseDirectory: File = File(filesDirectory, "BuyLedger-shared")

    /** 訂單照片的目錄；在資料庫的目錄裡，移開帳本時照片才會一起移開 */
    val photosDirectory: File = File(databaseDirectory, "OrderPhotos")

    /** 資料庫檔案，檔名由共用模組決定；`-wal` 與 `-shm` 接在它的檔名後面 */
    val databaseFile: File
        get() = File(toStorageLocation().databasePath)

    /** 放被移開的帳本的目錄，每一份是一個以時間命名的子目錄；App 不會刪除裡面的檔案 */
    val movedAsideDirectory: File = File(filesDirectory, "LedgerMovedAside")

    /**
     * 轉成共用模組的設定
     *
     * @param allowsCustomAiModels 是否可以自行輸入 AI 摘要的模型
     * @return 使用這些目錄與系統時間的設定
     */
    fun toSharedConfiguration(allowsCustomAiModels: Boolean): SharedConfiguration = SharedConfiguration(
        databaseDirectory = databaseDirectory.path,
        photosDirectory = photosDirectory.path,
        clockEpochMillis = null,
        allowsCustomAiModels = allowsCustomAiModels,
    )

    /**
     * 轉成啟動準備開啟資料庫時使用的位置
     *
     * @return 和 [toSharedConfiguration] 相同的兩個目錄
     */
    fun toStorageLocation(): LedgerStorageLocation = LedgerStorageLocation(
        databaseDirectory = databaseDirectory.path,
        photosDirectory = photosDirectory.path,
    )
}
