package com.leoho.buyledger.shared.data

import app.cash.sqldelight.db.QueryResult
import app.cash.sqldelight.db.SqlDriver

/** App 建立的資料表 */
internal fun SqlDriver.tableNames(): List<String> = executeQuery(
    identifier = null,
    sql = "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE 'sqlite_%' ORDER BY name",
    mapper = { cursor ->
        val names = mutableListOf<String>()
        while (cursor.next().value) names += requireNotNull(cursor.getString(0))
        QueryResult.Value(names)
    },
    parameters = 0,
).value

internal fun SqlDriver.rowCount(table: String): Long = executeQuery(
    identifier = null,
    sql = "SELECT count(*) FROM $table",
    mapper = { cursor ->
        cursor.next()
        QueryResult.Value(requireNotNull(cursor.getLong(0)))
    },
    parameters = 0,
).value

/** 只有一個文字值的查詢 */
internal fun SqlDriver.text(sql: String): String? = executeQuery(
    identifier = null,
    sql = sql,
    mapper = { cursor -> QueryResult.Value(if (cursor.next().value) cursor.getString(0) else null) },
    parameters = 0,
).value
