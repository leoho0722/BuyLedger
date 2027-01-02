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
            "$packageDirectory/ReminderReader.kt" to "/** 不呼叫 handle.write */\nsuspend fun fetch() = handle.read { }",
            "data/src/commonTest/kotlin/DatabaseHandleTest.kt" to directWrite,
            "debug-support/src/commonMain/kotlin/LedgerSeeder.kt" to directWrite,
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
            "data/src/iosMain/kotlin/ReminderReset.kt" to "suspend fun DatabaseHandle.reset() = write { }",
            "data/src/iosMain/kotlin/ReminderTools.kt" to "suspend fun reset() = with(handle) { write { } }",
        )

        // When
        val violations = LedgerWriteCallers.violations(sources)

        // Then
        val reason = "直接寫入資料庫，卻沒有登記到 LedgerWriteCallers；帳本的寫入要包在 LedgerWriter.write 內"
        val expected = listOf(
            "$packageDirectory/ReminderRepository.kt $reason",
            "$packageDirectory/TagRepository.kt $reason",
            "data/src/iosMain/kotlin/ReminderLedger.kt $reason",
            "data/src/iosMain/kotlin/ReminderReset.kt $reason",
            "data/src/iosMain/kotlin/ReminderTools.kt $reason",
        )
        assertEquals(expected, violations)
    }
}
