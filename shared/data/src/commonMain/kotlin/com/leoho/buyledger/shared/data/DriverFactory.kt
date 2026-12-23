package com.leoho.buyledger.shared.data

import app.cash.sqldelight.db.SqlDriver

/** 建立資料庫連線，由各平台實作；只有 [DatabaseHandle] 可以呼叫 */
public abstract class DriverFactory internal constructor() {

    /**
     * 讀取資料庫檔案記錄的 schema 版本，從未建立過 schema 時為 0
     *
     * 呼叫前檔案必須存在；讀取時不檢查版本，也不建立資料表。檔案讀不出來時丟出例外
     */
    internal abstract fun readSchemaVersion(location: LedgerStorageLocation): Long

    /**
     * 開啟資料庫，沒有 schema 時建立、版本較舊時升級；外鍵檢查與 WAL 一律開啟
     *
     * 可能到第一次查詢才真的開啟檔案，所以回傳不代表檔案可讀
     */
    internal abstract fun open(location: LedgerStorageLocation): SqlDriver
}
