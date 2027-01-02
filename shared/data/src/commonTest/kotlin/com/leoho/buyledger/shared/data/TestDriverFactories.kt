package com.leoho.buyledger.shared.data

import app.cash.sqldelight.db.QueryResult
import app.cash.sqldelight.db.SqlSchema
import com.leoho.buyledger.shared.data.schema.LedgerDatabase

/**
 * 建立讀寫真實檔案的連線工廠，由各平台實作
 *
 * @param schema 建立與升級使用的 schema
 * @return 讀寫 [LedgerStorageLocation] 所指檔案的 [DriverFactory]
 */
internal expect fun fileDriverFactory(
    schema: SqlSchema<QueryResult.Value<Unit>> = LedgerDatabase.Schema,
): DriverFactory

/**
 * 建立只存在記憶體的連線工廠，由各平台實作
 *
 * @return 不使用傳入位置的 [DriverFactory]，每次開啟都是新的空資料庫
 */
internal expect fun memoryDriverFactory(): DriverFactory
