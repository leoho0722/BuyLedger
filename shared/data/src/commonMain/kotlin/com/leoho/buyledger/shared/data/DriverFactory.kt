package com.leoho.buyledger.shared.data

import app.cash.sqldelight.db.QueryResult
import app.cash.sqldelight.db.SqlDriver
import app.cash.sqldelight.db.SqlSchema

/**
 * 建立資料庫連線，由各平台實作；只有 [DatabaseHandle] 可以呼叫
 *
 * @property schema 建立與升級資料庫使用的 schema；測試傳入較新的版本，才能確認升級沒有完成時的結果
 */
public abstract class DriverFactory internal constructor(internal val schema: SqlSchema<QueryResult.Value<Unit>>) {

    /**
     * 讀取資料庫檔案記錄的 schema 版本
     *
     * 呼叫前檔案必須存在；讀取時不檢查版本，也不建立資料表
     *
     * @param location 資料庫與照片的位置
     * @return 檔案記錄的版本，從未建立過 schema 時為 0
     * @throws Exception 檔案讀不出來時
     */
    internal abstract fun readSchemaVersion(location: LedgerStorageLocation): Long

    /**
     * 以不會升級的連線檢查既有的檔案有沒有毀損；毀損的檔案升級之後會被改寫，所以要先檢查
     *
     * @param location 資料庫與照片的位置，檔案必須存在
     * @return `quick_check` 沒有發現問題時為 `true`
     * @throws Exception 檔案讀不出來，或檢查沒有執行完時
     */
    internal abstract fun isIntact(location: LedgerStorageLocation): Boolean

    /**
     * 開啟資料庫，沒有 schema 時建立、版本較舊時升級；外鍵檢查與 WAL 一律開啟
     *
     * 交易提交後內容已經寫進儲存裝置，斷電也不會復原：照片檔在提交之後立刻刪除，
     * 提交若被復原，訂單會指向已刪除的照片
     *
     * 可能到第一次查詢才真的開啟檔案，所以回傳不代表檔案可讀
     *
     * @param location 資料庫與照片的位置
     * @return 資料庫驅動
     */
    internal abstract fun open(location: LedgerStorageLocation): SqlDriver

    /**
     * 判斷開啟或讀取資料庫時的例外，是不是代表檔案本身已經毀損
     *
     * 只認 SQLite 的 `SQLITE_CORRUPT` 與 `SQLITE_NOTADB`；其他錯誤可能只是這次失敗，不可以當成毀損
     *
     * @param error 開啟或讀取時丟出的例外
     * @return 例外或它的原因是上述兩種錯誤時為 `true`
     */
    internal abstract fun indicatesDamage(error: Throwable): Boolean
}
