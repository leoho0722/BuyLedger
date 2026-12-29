@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.platform.backend

import com.google.android.gms.common.api.ApiException
import com.google.android.gms.common.api.Status
import com.google.android.play.core.integrity.model.IntegrityErrorCode
import com.leoho.buyledger.shared.capabilities.SecretText
import com.leoho.buyledger.shared.network.AppCheckTokenKind
import com.leoho.buyledger.shared.network.AppCheckTokenResult
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import java.io.IOException
import java.net.UnknownHostException
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試 App Check token 的種類與失敗的分類；Firebase 使用替身 */
class DeviceAppCheckTokenSourceTest {

    /** 寫進 log 的內容 */
    private val warnings = mutableListOf<String>()

    /** 驗證每一種要求都取得對應的 token */
    @Test
    fun token_每一種要求_取得對應的token() = runTest {
        // Given
        val source = makeSource(
            FakeAppCheckTokenFetcher(
                reusable = { isRenewed -> if (isRenewed) "renewed" else "cached" },
                limitedUse = { "limited-use" },
            ),
        )

        // When
        val tokens = AppCheckTokenKind.entries.associateWith { source.token(it) }

        // Then
        val expected = mapOf(
            AppCheckTokenKind.CACHED to "cached",
            AppCheckTokenKind.RENEWED to "renewed",
            AppCheckTokenKind.LIMITED_USE to "limited-use",
        )
        assertEquals(expected.mapValues { AppCheckTokenResult.Issued(SecretText(it.value)) }, tokens)
        assertEquals(emptyList(), warnings)
    }

    // spectra-scenario: backend-client-access / The device is offline
    /** 驗證沒有網路與 Play Integrity 回報的網路錯誤都是連不上 */
    @Test
    fun token_網路的錯誤_連不上() = runTest {
        for (error in listOf(IOException(), UnknownHostException(), apiException(IntegrityErrorCode.NETWORK_ERROR))) {
            // When
            val result = makeSource(failingFetcher(error)).token(AppCheckTokenKind.CACHED)

            // Then
            assertEquals(AppCheckTokenResult.Unreachable, result, "$error")
        }
    }

    // spectra-scenario: backend-client-access / App Check provides no token
    // spectra-scenario: backend-client-access / An Android app that Google Play did not install
    /** 驗證其他錯誤都是給不出 token，包含 App 不是從 Google Play 安裝與驗證方式自己取消 */
    @Test
    fun token_其他錯誤_給不出token() = runTest {
        val errors = listOf(
            apiException(IntegrityErrorCode.PLAY_STORE_NOT_FOUND),
            apiException(IntegrityErrorCode.GOOGLE_SERVER_UNAVAILABLE),
            // 伺服器拒絕時 Firebase 丟出 `FirebaseException`，它的建構子不能在 JVM 執行
            Exception(SERVER_REJECTION),
            IllegalArgumentException(),
            CancellationException(),
        )
        for (error in errors) {
            // When
            val result = makeSource(failingFetcher(error)).token(AppCheckTokenKind.LIMITED_USE)

            // Then
            assertEquals(AppCheckTokenResult.Refused, result, "$error")
        }
    }

    /** 驗證沒有 Firebase 的設定時給不出 token，並記下原因 */
    @Test
    fun token_沒有Firebase的設定_給不出token() = runTest {
        // When
        val result = makeSource(fetcher = null).token(AppCheckTokenKind.CACHED)

        // Then
        assertEquals(AppCheckTokenResult.Refused, result)
        assertEquals(1, warnings.size)
    }

    /** 驗證紀錄有代碼，沒有錯誤的內容；伺服器拒絕時代碼是 HTTP 狀態碼 */
    @Test
    fun token_失敗_紀錄只有種類與代碼() = runTest {
        // When
        listOf(
            apiException(IntegrityErrorCode.PLAY_STORE_NOT_FOUND),
            IOException("https://example.com/secret"),
            Exception(SERVER_REJECTION),
        ).forEach { makeSource(failingFetcher(it)).token(AppCheckTokenKind.CACHED) }

        // Then
        assertEquals(
            listOf(
                "取得 App Check token 失敗：ApiException，代碼 ${IntegrityErrorCode.PLAY_STORE_NOT_FOUND}",
                "取得 App Check token 失敗：IOException，代碼 無",
                "取得 App Check token 失敗：Exception，代碼 403",
            ),
            warnings,
        )
    }

    /** 驗證呼叫端取消時立刻結束，不當成失敗 */
    @Test
    fun token_等待中取消_立刻結束而且不記錄失敗() = runTest {
        // Given
        var hasReturned = false
        val source = makeSource(FakeAppCheckTokenFetcher(reusable = { awaitCancellation() }))
        val request = launch {
            source.token(AppCheckTokenKind.CACHED)
            hasReturned = true
        }
        runCurrent()

        // When
        request.cancel()
        runCurrent()

        // Then
        assertTrue(request.isCompleted)
        assertFalse(hasReturned)
        assertEquals(emptyList(), warnings)
    }

    /** 驗證 Firebase 的設定少一項就不算完整 */
    @Test
    fun isComplete_少一項設定_不完整() {
        // Given
        val settings = FirebaseSettings(projectId = "id", projectNumber = "1", appId = "app", apiKey = "key")

        // When
        val incomplete = listOf(
            settings.copy(projectId = ""),
            settings.copy(projectNumber = ""),
            settings.copy(appId = " "),
            settings.copy(apiKey = ""),
        )

        // Then
        assertTrue(settings.isComplete)
        assertEquals(List(incomplete.size) { false }, incomplete.map { it.isComplete })
    }

    /**
     * 建立受測的實作
     *
     * @param fetcher 代替 Firebase 的替身
     * @return 把紀錄放進 [warnings] 的實作
     */
    private fun makeSource(fetcher: AppCheckTokenFetcher?) =
        DeviceAppCheckTokenSource(fetcher, logWarning = { warnings += it })

    /**
     * 每次都丟出同一個錯誤的替身
     *
     * @param error 要丟出的錯誤
     * @return 替身
     */
    private fun failingFetcher(error: Exception) =
        FakeAppCheckTokenFetcher(reusable = { throw error }, limitedUse = { throw error })

    /**
     * Play Integrity 回報的錯誤
     *
     * @param code 錯誤代碼
     * @return 帶有 [code] 的錯誤
     */
    private fun apiException(code: Int) = ApiException(Status(code))

    /** 測試使用的錯誤 */
    private companion object {

        /** App Check 的伺服器拒絕時，Firebase 丟出的訊息 */
        const val SERVER_REJECTION = "Error returned from API. code: 403 body: App attestation failed."
    }
}

/**
 * 代替 Firebase 的 token 來源
 *
 * @property reusable 要求可以重複使用的 token 時執行，參數是要不要換新
 * @property limitedUse 要求有效時間較短的 token 時執行
 */
private class FakeAppCheckTokenFetcher(
    private val reusable: suspend (Boolean) -> String,
    private val limitedUse: suspend () -> String = { error("沒有準備有效時間較短的 token") },
) : AppCheckTokenFetcher {

    /**
     * 取得可以重複使用的 token
     *
     * @param isRenewed 是否換新
     * @return [reusable] 的結果
     */
    override suspend fun fetchReusable(isRenewed: Boolean): String = reusable(isRenewed)

    /**
     * 取得有效時間較短的 token
     *
     * @return [limitedUse] 的結果
     */
    override suspend fun fetchLimitedUse(): String = limitedUse()
}
