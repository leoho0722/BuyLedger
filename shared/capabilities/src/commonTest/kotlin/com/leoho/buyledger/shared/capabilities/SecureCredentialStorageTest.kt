package com.leoho.buyledger.shared.capabilities

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlinx.coroutines.test.runTest

/** 測試包裝函式把平台丟出的錯誤與讀取失敗轉成結果 */
class SecureCredentialStorageTest {

    /** 測試使用的假金鑰 */
    private val key = SecretText("test-own-key-7f3a")

    /** 驗證只有找到金鑰時回傳內容，沒有存過、讀取失敗與丟出錯誤都是 `null` */
    @Test
    fun readOrNull_每種結果_只有找到時有內容() = runTest {
        // Given
        val cases = listOf<Pair<(String) -> CredentialReadResult, SecretText?>>(
            Pair({ CredentialReadResult.Found(key) }, key),
            Pair({ CredentialReadResult.Missing }, null),
            Pair({ CredentialReadResult.Failed(CredentialStorageFailure.UNAVAILABLE) }, null),
            Pair({ error("platform") }, null),
        )

        for ((result, expected) in cases) {
            // When
            val credential = StubSecureCredentialStorage(onRead = result).readOrNull("anthropic")

            // Then
            assertEquals(expected, credential)
        }
        assertNull(StubSecureCredentialStorage().readOrNull("anthropic"))
    }

    /** 驗證儲存與清除時平台丟出錯誤，都轉成失敗 */
    @Test
    fun saveOrFailure與deleteOrFailure_平台丟出錯誤_轉成失敗() = runTest {
        // Given
        val store = StubSecureCredentialStorage(onWrite = { error("platform") })
        val expected = CredentialWriteResult.Failed(CredentialStorageFailure.FAILED)

        // When
        val saved = store.saveOrFailure("anthropic", key)
        val deleted = store.deleteOrFailure("anthropic")

        // Then
        assertEquals(expected, saved)
        assertEquals(expected, deleted)
    }
}
