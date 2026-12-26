@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.capabilities

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.flow.toList
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest

/** 測試 [launchReadiness] 與 [resolveOrFailure] 包裝平台啟動準備的行為 */
class AppLaunchPreparerTest {

    /** 驗證結果依送出的順序交付，平台返回時串流結束 */
    @Test
    fun launchReadiness_平台送完返回_依序交付後結束() = runTest {
        // Given
        val platform = FakeAppLaunchPreparer()
        val expected = listOf(
            LaunchReadiness.Preparing(isUpdatingData = true),
            LaunchReadiness.DataAvailable(LegacyDataState.PENDING_IMPORT),
        )
        expected.forEach { platform.source.trySend(it) }
        platform.source.close()

        // When
        val results = platform.launchReadiness().toList()

        // Then
        assertEquals(expected, results)
    }

    /** 驗證平台丟出錯誤時已送出的結果照常交付，串流正常結束 */
    @Test
    fun launchReadiness_平台丟出錯誤_串流正常結束() = runTest {
        // Given
        val platform = FakeAppLaunchPreparer()
        platform.source.trySend(LaunchReadiness.Preparing(isUpdatingData = false))
        platform.source.close(IllegalStateException("error"))

        // When
        val results = platform.launchReadiness().toList()

        // Then
        assertEquals(listOf<LaunchReadiness>(LaunchReadiness.Preparing(isUpdatingData = false)), results)
    }

    /** 驗證收集端取消時平台收到取消，之後送出的結果不交付 */
    @Test
    fun launchReadiness_收集端取消_平台收到取消且不再交付() = runTest {
        // Given
        val platform = FakeAppLaunchPreparer()
        val results = mutableListOf<LaunchReadiness>()
        val job = launch { platform.launchReadiness().toList(results) }
        platform.source.trySend(LaunchReadiness.Preparing(isUpdatingData = true))
        runCurrent()

        // When
        job.cancelAndJoin()

        // Then
        assertTrue(platform.isCancelled)
        assertEquals(listOf<LaunchReadiness>(LaunchReadiness.Preparing(isUpdatingData = true)), results)
    }

    /** 驗證平台正常返回時回傳成功，代碼與說明字串原樣交給平台 */
    @Test
    fun resolveOrFailure_平台正常返回_回傳成功且原樣交回() = runTest {
        // Given
        val platform = FakeAppLaunchPreparer()

        // When
        val isFinished = platform.resolveOrFailure("retry", "reason")

        // Then
        assertTrue(isFinished)
        assertEquals(listOf("retry" to "reason"), platform.resolutions)
    }

    /** 驗證平台丟出錯誤時回傳失敗 */
    @Test
    fun resolveOrFailure_平台丟出錯誤_回傳失敗() = runTest {
        // Given
        val platform = FakeAppLaunchPreparer()
        platform.resolutionFailure = IllegalStateException("error")

        // When
        val isFinished = platform.resolveOrFailure("retry", "reason")

        // Then
        assertFalse(isFinished)
    }

    /** 驗證呼叫端沒有被取消時，平台自行丟出的取消例外視為失敗 */
    @Test
    fun resolveOrFailure_平台自行丟出取消例外_回傳失敗() = runTest {
        // Given
        val platform = FakeAppLaunchPreparer()
        platform.resolutionFailure = CancellationException("platform")

        // When
        val isFinished = platform.resolveOrFailure("retry", "reason")

        // Then
        assertFalse(isFinished)
    }

    /** 驗證呼叫端被取消時往外拋出取消，不回傳結果 */
    @Test
    fun resolveOrFailure_呼叫端被取消_往外拋出取消() = runTest {
        // Given
        val platform = FakeAppLaunchPreparer()
        platform.holdsResolution = true
        var result: Boolean? = null
        val job = launch { result = platform.resolveOrFailure("retry", "reason") }
        runCurrent()

        // When
        job.cancelAndJoin()

        // Then
        assertNull(result)
        assertEquals(listOf("retry" to "reason"), platform.resolutions)
    }
}
