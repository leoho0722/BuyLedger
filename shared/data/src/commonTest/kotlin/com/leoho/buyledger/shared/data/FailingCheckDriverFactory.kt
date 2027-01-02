package com.leoho.buyledger.shared.data

/**
 * 只有完整性檢查會失敗的記憶體連線
 *
 * @property isDamaged 失敗時是否代表檔案毀損
 */
internal class FailingCheckDriverFactory(private val isDamaged: Boolean) : DriverFactory() {

    /** 實際建立連線的工廠 */
    private val base = memoryDriverFactory()

    /**
     * 讀取記憶體資料庫的版本
     *
     * @param location 資料庫與照片的位置
     * @return 和 [base] 相同
     */
    override fun readSchemaVersion(location: LedgerStorageLocation) = base.readSchemaVersion(location)

    /**
     * 開啟記憶體的資料庫
     *
     * @param location 資料庫與照片的位置
     * @return 執行 `PRAGMA quick_check` 會失敗的連線
     */
    override fun open(location: LedgerStorageLocation) =
        FailingQueryDriver(base.open(location)).apply { failingSql = "PRAGMA quick_check" }

    /**
     * 判斷是否毀損
     *
     * @param error 開啟或讀取時丟出的例外
     * @return [isDamaged]
     */
    override fun indicatesDamage(error: Throwable) = isDamaged
}
