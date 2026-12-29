package com.leoho.buyledger.shared.capabilities

import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試 [applyConsentOrFailure] 把選擇交給平台 */
class TelemetryCollectorTest {

    /** 驗證每種選擇原樣交給平台，平台正常返回時回報成功 */
    @Test
    fun applyConsentOrFailure_平台正常返回_回報成功() = runTest {
        for (consent in TelemetryConsent.entries) {
            // Given
            val applied = mutableListOf<TelemetryConsent>()
            val collector = ScriptedTelemetryCollector { applied += it }

            // When
            val isApplied = collector.applyConsentOrFailure(consent)

            // Then
            assertTrue(isApplied)
            assertEquals(listOf(consent), applied)
        }
    }

    /** 驗證平台丟出錯誤或自行丟出取消時回報失敗 */
    @Test
    fun applyConsentOrFailure_平台丟出錯誤_回報失敗() = runTest {
        for (error in listOf(IllegalStateException("error"), CancellationException("cancelled"))) {
            // Given
            val collector = ScriptedTelemetryCollector { throw error }

            // When
            val isApplied = collector.applyConsentOrFailure(TelemetryConsent.GRANTED)

            // Then
            assertFalse(isApplied)
        }
    }

    /**
     * 依腳本回應的平台
     *
     * @property script 套用選擇時執行的內容
     */
    private class ScriptedTelemetryCollector(private val script: (TelemetryConsent) -> Unit) : TelemetryCollector {

        /**
         * 執行腳本
         *
         * @param consent 使用者目前的選擇
         */
        override suspend fun applyConsent(consent: TelemetryConsent) = script(consent)
    }
}
