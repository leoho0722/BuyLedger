package com.leoho.buyledger.shared.data

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** 帳本不能使用的原因、處置，以及和字串之間的轉換 */
class LaunchFailureTest {

    /** 驗證每一種原因轉成字串再讀回後相同，內容不同時字串也不同 */
    @Test
    fun decode_轉成字串再讀回_和原本相同() {
        // Given
        val failures = LaunchFailureReason.entries.flatMap { reason ->
            listOf(false, true).map { LaunchFailure(reason, it) }
        }

        // When
        val encoded = failures.map { it.encode() }

        // Then
        assertEquals(failures, encoded.map { LaunchFailure.decode(it) })
        assertEquals(failures.size, encoded.toSet().size)
    }

    /** 驗證字串不是由 App 產生時沒有結果，不猜測原因 */
    @Test
    fun decode_不認得的字串_沒有結果() {
        for (explanation in listOf("", "DAMAGED", "OTHER@false", "DAMAGED@other", "DAMAGED@@false")) {
            assertNull(LaunchFailure.decode(explanation), explanation)
        }
    }

    // spectra-scenario: persistence-failure-recovery / A damaged ledger
    /** 驗證每一種原因可以做的事與順序，不會改變帳本的在前 */
    @Test
    fun choices_每一種原因_至少有一個處置() {
        // Given
        val expected = mapOf(
            LaunchFailureReason.UNREADABLE to listOf(LaunchResolution.RETRY, LaunchResolution.MOVE_ASIDE),
            LaunchFailureReason.NEWER_SCHEMA to listOf(LaunchResolution.MOVE_ASIDE),
            LaunchFailureReason.DAMAGED to listOf(LaunchResolution.RETRY, LaunchResolution.MOVE_ASIDE),
            LaunchFailureReason.OPENING_INTERRUPTED to listOf(LaunchResolution.RETRY, LaunchResolution.MOVE_ASIDE),
            LaunchFailureReason.MISSING to listOf(LaunchResolution.START_EMPTY),
            LaunchFailureReason.NOT_UPGRADED to listOf(LaunchResolution.RETRY),
            LaunchFailureReason.NOT_CREATED to listOf(LaunchResolution.RETRY),
            LaunchFailureReason.RECORD_NOT_WRITTEN to listOf(LaunchResolution.RETRY),
        )

        // When
        val choices = LaunchFailureReason.entries.associateWith { reason -> reason.choices.map { it.resolution } }

        // Then
        assertEquals(expected, choices)
        assertTrue(choices.values.none { it.isEmpty() })
    }

    /** 驗證處置的代碼可以還原，只有從空白帳本開始的處置要先確認 */
    @Test
    fun find_每一種處置的代碼_還原成同一種處置() {
        // When
        val found = LaunchResolution.entries.map { LaunchResolution.find(it.code) }

        // Then
        assertEquals(LaunchResolution.entries.toList(), found)
        assertEquals(
            listOf("retry" to false, "moveAside" to true, "startEmpty" to true),
            LaunchResolution.entries.map { it.code to it.startsEmptyLedger },
        )
        assertNull(LaunchResolution.find("other"))
    }
}
