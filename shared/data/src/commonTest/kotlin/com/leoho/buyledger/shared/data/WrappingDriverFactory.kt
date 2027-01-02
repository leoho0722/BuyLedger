package com.leoho.buyledger.shared.data

import app.cash.sqldelight.db.SqlDriver

/**
 * 換掉另一個工廠開啟的連線，其餘和它相同
 *
 * @property base 實際開啟資料庫的工廠
 * @property wrap 把開啟的連線換成測試要用的連線
 */
internal open class WrappingDriverFactory(
    private val base: DriverFactory,
    private val wrap: (SqlDriver) -> SqlDriver,
) : DriverFactory(base.schema) {

    /**
     * 讀取檔案記錄的 schema 版本
     *
     * @param location 資料庫與照片的位置
     * @return 和 [base] 相同
     */
    override fun readSchemaVersion(location: LedgerStorageLocation): Long = base.readSchemaVersion(location)

    /**
     * 檢查檔案有沒有毀損
     *
     * @param location 資料庫與照片的位置
     * @return 和 [base] 相同
     */
    override fun isIntact(location: LedgerStorageLocation): Boolean = base.isIntact(location)

    /**
     * 開啟資料庫
     *
     * @param location 資料庫與照片的位置
     * @return 經過 [wrap] 的連線
     */
    override fun open(location: LedgerStorageLocation): SqlDriver = wrap(base.open(location))

    /**
     * 判斷是否毀損
     *
     * @param error 開啟或讀取時丟出的例外
     * @return 和 [base] 相同
     */
    override fun indicatesDamage(error: Throwable): Boolean = base.indicatesDamage(error)
}
