package com.leoho.buyledger.shared.coremodel

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineStart
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runTest

/** 測試 [callPlatform] 分得出自己被取消與平台丟出的錯誤 */
class CallPlatformTest {

    /** 驗證沒有丟出錯誤時回傳平台的結果 */
    @Test
    fun callPlatform_正常返回_回傳平台的結果() = runTest {
        // When
        val result = callPlatform(onFailure = { "failed" }) { "value" }

        // Then
        assertEquals("value", result)
    }

    /** 驗證平台丟出一般錯誤或自行丟出取消時都算失敗，之後的程式照常執行 */
    @Test
    fun callPlatform_自己沒有被取消而平台丟出錯誤_轉成失敗的結果() = runTest {
        for (error in listOf(IllegalStateException("error"), CancellationException("cancelled"))) {
            // When
            val result = callPlatform<Throwable?>(onFailure = { it }) { throw error }

            // Then
            assertEquals(error::class, result?.let { it::class })
            assertEquals(error.message, result?.message)
        }
    }

    /** 驗證自己被取消時往外拋，不轉成失敗的結果 */
    @Test
    fun callPlatform_自己被取消_往外拋() = runTest {
        // Given
        var hasFailed = false
        var hasReturned = false
        val job = launch(start = CoroutineStart.UNDISPATCHED) {
            callPlatform(onFailure = { hasFailed = true }) { awaitCancellation() }
            hasReturned = true
        }

        // When
        job.cancel()
        job.join()

        // Then
        assertTrue(job.isCancelled)
        assertFalse(hasFailed)
        assertFalse(hasReturned)
    }
}
