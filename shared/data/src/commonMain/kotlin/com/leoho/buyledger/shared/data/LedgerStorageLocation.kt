package com.leoho.buyledger.shared.data

/**
 * 共用資料庫與照片的位置，由各平台傳入
 *
 * @property databaseDirectory 資料庫檔案所在的目錄
 * @property photosDirectory 照片檔所在的目錄
 */
public data class LedgerStorageLocation(
    val databaseDirectory: String,
    val photosDirectory: String,
) {

    /** 平台放新照片暫存檔的目錄，開啟或建立資料庫之後就存在；和照片在同一個目錄下才能直接搬移 */
    val photoStagingDirectory: String
        get() = "$photosDirectory/$STAGING_DIRECTORY_NAME"

    internal val databasePath: String
        get() = "$databaseDirectory/$DATABASE_NAME"

    internal companion object {

        /** 資料庫的檔名；`-wal` 與 `-shm` 接在它後面 */
        const val DATABASE_NAME = "BuyLedger-shared.db"

        const val STAGING_DIRECTORY_NAME = ".staging"
    }
}
