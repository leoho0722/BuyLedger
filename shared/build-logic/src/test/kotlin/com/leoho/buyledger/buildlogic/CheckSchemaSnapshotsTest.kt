package com.leoho.buyledger.buildlogic

import kotlin.test.Test
import kotlin.test.assertEquals

/** 資料庫結構快照檢查的單元測試 */
class CheckSchemaSnapshotsTest {

    /** 驗證第一版沒有遷移檔，只需要一份快照 */
    @Test
    fun violations_第一版只有一份快照_沒有違規() {
        assertEquals(emptyList(), CheckSchemaSnapshots.violations(migrations = emptySet(), snapshots = setOf("1.db")))
    }

    /** 驗證每個版本都有快照時沒有違規 */
    @Test
    fun violations_每個版本都有快照_沒有違規() {
        // Given
        val migrations = setOf("1.sqm", "2.sqm")
        val snapshots = setOf("1.db", "2.db", "3.db")

        // When / Then
        assertEquals(emptyList(), CheckSchemaSnapshots.violations(migrations, snapshots))
    }

    // spectra-scenario: shared-ledger-database / A version without a snapshot
    /** 驗證加了遷移檔而沒有提交新版本的快照時，指出缺少的版本 */
    @Test
    fun violations_有遷移檔而沒有新版本的快照_指出版本() {
        assertEquals(
            listOf("第 2 版沒有快照 2.db"),
            CheckSchemaSnapshots.violations(migrations = setOf("1.sqm"), snapshots = setOf("1.db")),
        )
    }

    /** 驗證沒有任何快照時也失敗；外掛只驗證存在的快照，這時不會檢查任何東西 */
    @Test
    fun violations_沒有快照_指出第一版() {
        assertEquals(
            listOf("第 1 版沒有快照 1.db"),
            CheckSchemaSnapshots.violations(migrations = emptySet(), snapshots = emptySet()),
        )
    }

    /** 驗證多出的快照與不連續的遷移檔都會列出 */
    @Test
    fun violations_多出的快照與不連續的遷移檔_列出檔名() {
        // Given
        val migrations = setOf("1.sqm", "3.sqm")
        val snapshots = setOf("1.db", "2.db", "3.db", "4.db", "copy.db")

        // When
        val violations = CheckSchemaSnapshots.violations(migrations, snapshots)

        // Then
        val expected = listOf(
            "4.db 沒有對應的版本",
            "copy.db 沒有對應的版本",
            "遷移檔要從 1.sqm 開始連續編號，少了 2.sqm",
        )
        assertEquals(expected, violations)
    }
}
