package com.leoho.buyledger.shared.data

import app.cash.sqldelight.db.QueryResult
import app.cash.sqldelight.db.SqlDriver
import app.cash.sqldelight.driver.jdbc.sqlite.JdbcSqliteDriver
import kotlin.test.Test
import kotlin.test.assertEquals

/** 只有電腦上的測試讀得到 repo 裡的快照，所以在 Android host 執行 */
class FirstVersionSchemaTest {

    /** 驗證測試建立的第 1 版帳本，結構和隨 build 發出的第 1 版快照相同 */
    @Test
    fun create_第1版_和發出的快照相同() {
        // Given：唯讀開啟，不可以改到已經發出的快照
        val snapshot = JdbcSqliteDriver("jdbc:sqlite:file:$SNAPSHOT_PATH?mode=ro&immutable=1")
        val created = JdbcSqliteDriver(JdbcSqliteDriver.IN_MEMORY)

        // When
        FirstVersionSchema().create(created)

        // Then
        assertEquals(snapshot.definitions(), created.definitions())
        snapshot.close()
        created.close()
    }

    /**
     * 讀出資料表與索引的定義
     *
     * @return 以名稱為鍵的 SQL；不含 SQLite 自己建立的項目
     */
    private fun SqlDriver.definitions(): Map<String, String?> = executeQuery(
        identifier = null,
        sql = "SELECT name, sql FROM sqlite_master WHERE name NOT LIKE 'sqlite_%'",
        mapper = { cursor ->
            val definitions = mutableMapOf<String, String?>()
            while (cursor.next().value) definitions[requireNotNull(cursor.getString(0))] = cursor.getString(1)
            QueryResult.Value(definitions)
        },
        parameters = 0,
    ).value

    /** 快照的位置 */
    private companion object {

        /** 從模組目錄算起的路徑，Gradle 在模組目錄執行測試 */
        const val SNAPSHOT_PATH = "src/commonMain/sqldelight/databases/1.db"
    }
}
