package com.leoho.buyledger.shared.data

import app.cash.sqldelight.db.QueryResult
import app.cash.sqldelight.db.SqlDriver

/**
 * 列出資料庫中的資料表名稱
 *
 * @return App 建立的資料表名稱，依名稱排序；不含 SQLite (`sqlite_` 開頭) 與 Android 系統 (`android_metadata`) 的資料表
 * @throws IllegalArgumentException 查詢結果的名稱是 `null` 時
 */
internal fun SqlDriver.tableNames(): List<String> = executeQuery(
    identifier = null,
    sql = """
        SELECT name FROM sqlite_master
        WHERE type = 'table' AND name NOT LIKE 'sqlite_%' AND name <> 'android_metadata'
        ORDER BY name
    """,
    mapper = { cursor ->
        val names = mutableListOf<String>()
        while (cursor.next().value) names += requireNotNull(cursor.getString(0))
        QueryResult.Value(names)
    },
    parameters = 0,
).value

/**
 * 查詢資料表中有幾列資料
 *
 * @param table 資料表名稱，直接拼進 SQL 不做跳脫
 * @return 列數，即 `count(*)` 的結果
 * @throws IllegalArgumentException 查詢結果是 `null` 時
 */
internal fun SqlDriver.rowCount(table: String): Long = executeQuery(
    identifier = null,
    sql = "SELECT count(*) FROM $table",
    mapper = { cursor ->
        cursor.next()
        QueryResult.Value(requireNotNull(cursor.getLong(0)))
    },
    parameters = 0,
).value

/**
 * 只有一個文字值的查詢
 *
 * @param sql 要執行的查詢，不帶參數
 * @return 第一列第一欄的文字；沒有資料列，或該欄是 `null` 時是 `null`
 */
internal fun SqlDriver.text(sql: String): String? = executeQuery(
    identifier = null,
    sql = sql,
    mapper = { cursor -> QueryResult.Value(if (cursor.next().value) cursor.getString(0) else null) },
    parameters = 0,
).value
