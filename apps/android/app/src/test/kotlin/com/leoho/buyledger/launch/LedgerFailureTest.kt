package com.leoho.buyledger.launch

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

/** 測試帳本不能使用的原因與字串之間的轉換 */
class LedgerFailureTest {

    /** 驗證每一種原因轉成字串再讀回後相同，有沒有還沒做完的移開都一樣 */
    @Test
    fun decode_轉成字串再讀回_和原本相同() {
        // Given
        val failures = LedgerFailure.Reason.entries.flatMap { reason ->
            listOf(false, true).map { LedgerFailure(reason, it) }
        }

        // When
        val decoded = failures.map { LedgerFailure.decode(it.encode()) }

        // Then
        assertEquals(failures, decoded)
    }

    /** 驗證字串不是由 App 產生時失敗，不猜測原因 */
    @Test
    fun decode_不認得的字串_丟出例外() {
        for (explanation in listOf("storeUnreadable", "DAMAGED", "OTHER@false", "DAMAGED@other", "DAMAGED@@false")) {
            assertFailsWith<IllegalArgumentException>(explanation) { LedgerFailure.decode(explanation) }
        }
    }
}
