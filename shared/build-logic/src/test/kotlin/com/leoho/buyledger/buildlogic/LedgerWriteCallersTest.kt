package com.leoho.buyledger.buildlogic

import kotlin.test.Test
import kotlin.test.assertEquals

/** 可以直接寫入資料庫的檔案清單的單元測試 */
class LedgerWriteCallersTest {

    /** `:data` 正式原始碼的套件目錄 */
    private val packageDirectory = "data/src/commonMain/kotlin/com/leoho/buyledger/shared/data"

    /** 直接寫入資料庫的原始碼範例 */
    private val directWrite = "class Store(val handle: DatabaseHandle) { suspend fun save() = handle.write { } }"

    /** 驗證登記過的檔案、只經過寫入器的檔案、測試與其他模組都沒有違規 */
    @Test
    fun violations_登記的檔案與測試_沒有違規() {
        // Given
        val sources = mapOf(
            "$packageDirectory/OrderRepository.kt" to "writer.write { handle.writePhotos { _, _ -> } }",
            "$packageDirectory/photo/PhotoStore.kt" to "handle.writePhotos { _, _ -> }",
            "$packageDirectory/ReminderRepository.kt" to "fun save() = writer.write { orders.commit() }",
            "$packageDirectory/ReminderReader.kt" to "suspend fun fetch() = handle.read { }",
            "data/src/commonTest/kotlin/DatabaseHandleTest.kt" to directWrite,
            "migration/src/iosMain/kotlin/LedgerReset.kt" to directWrite,
        )

        // When / Then
        assertEquals(emptyList(), LedgerWriteCallers.violations(sources))
    }

    /** 驗證沒有登記的檔案以任何名稱持有資料庫並寫入時都會被指出 */
    @Test
    fun violations_沒有登記的檔案寫入資料庫_指出檔案() {
        // Given
        val sources = mapOf(
            "$packageDirectory/ReminderRepository.kt" to directWrite,
            "$packageDirectory/TagRepository.kt" to
                "class Tags(val database: DatabaseHandle)\nfun save() = database\n    .commit { }",
            "data/src/iosMain/kotlin/ReminderLedger.kt" to "handle.writePhotos { _, _ -> }",
        )

        // When
        val violations = LedgerWriteCallers.violations(sources)

        // Then
        val reason = "直接寫入資料庫，帳本的寫入要經過 LedgerWriter；不是帳本內容時登記到 LedgerWriteCallers"
        val expected = listOf(
            "$packageDirectory/ReminderRepository.kt $reason",
            "$packageDirectory/TagRepository.kt $reason",
            "data/src/iosMain/kotlin/ReminderLedger.kt $reason",
        )
        assertEquals(expected, violations)
    }
}
