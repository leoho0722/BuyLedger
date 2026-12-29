package com.leoho.buyledger.platform.credentials

import com.google.android.gms.auth.blockstore.BlockstoreStatusCodes
import com.google.android.gms.common.Feature
import com.google.android.gms.common.api.ApiException
import com.google.android.gms.common.api.CommonStatusCodes
import com.google.android.gms.common.api.Status
import com.google.android.gms.common.api.UnsupportedApiCallException
import com.leoho.buyledger.shared.capabilities.CredentialReadResult
import com.leoho.buyledger.shared.capabilities.CredentialStorageFailure
import com.leoho.buyledger.shared.capabilities.CredentialWriteResult
import com.leoho.buyledger.shared.capabilities.SecretText
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試保存自填金鑰的規則；Block Store 使用替身 */
class DeviceCredentialStorageTest {

    /** 代替 Block Store，一開始可以使用而且是空的 */
    private val entries = FakeCredentialEntryStore()

    /** 寫進 log 的內容 */
    private val warnings = mutableListOf<String>()

    /** 受測的實作 */
    private val storage = DeviceCredentialStorage(entries, keyPrefix = "test.", logWarning = { warnings += it })

    // spectra-scenario: api-key-handling / The saved key is kept in Block Store on Android
    /** 驗證存過的金鑰讀得回來，而且以帳號名稱分開存放 */
    @Test
    fun save_第一次儲存_讀取得到相同的金鑰() = runTest {
        // When
        val result = storage.save(ACCOUNT, KEY)

        // Then
        assertEquals(CredentialWriteResult.Succeeded, result)
        assertEquals(CredentialReadResult.Found(KEY), storage.read(ACCOUNT))
        assertEquals(CredentialReadResult.Missing, storage.read("other"))
        assertEquals(setOf("test.$ACCOUNT"), entries.saved.keys)
    }

    /** 驗證再存一次時換成新的金鑰 */
    @Test
    fun save_已經有金鑰_換成新的() = runTest {
        // Given
        storage.save(ACCOUNT, KEY)

        // When
        storage.save(ACCOUNT, SecretText("replaced"))

        // Then
        assertContentEquals("replaced".encodeToByteArray(), entries.saved["test.$ACCOUNT"]?.bytes)
    }

    // spectra-scenario: api-key-handling / The saved key is kept in Block Store on Android
    /** 驗證雲端備份有端對端加密時才備份到雲端 */
    @Test
    fun save_備份的加密狀態不同_決定要不要備份到雲端() = runTest {
        for (isEncrypted in listOf(true, false)) {
            // Given
            entries.isEncrypted = isEncrypted

            // When
            storage.save(ACCOUNT, KEY)

            // Then
            assertEquals(isEncrypted, entries.saved.getValue("test.$ACCOUNT").isBackedUpToCloud)
        }
    }

    /** 驗證清除之後讀不到，沒有存過時清除也算成功 */
    @Test
    fun delete_存過與沒有存過_都成功而且讀不到() = runTest {
        // Given
        storage.save(ACCOUNT, KEY)

        // Then
        repeat(2) {
            assertEquals(CredentialWriteResult.Succeeded, storage.delete(ACCOUNT))
            assertEquals(CredentialReadResult.Missing, storage.read(ACCOUNT))
        }
    }

    // spectra-scenario: api-key-handling / Block Store is unavailable on Android
    /** 驗證沒有可用的 Google Play services 時讀取視為沒有存過，寫入回報不能使用，都留下紀錄而且不呼叫 Block Store */
    @Test
    fun allOperations_沒有可用的服務_讀取沒有而寫入回報不能使用() = runTest {
        // Given
        entries.isUsable = false

        // Then
        val unavailable = CredentialWriteResult.Failed(CredentialStorageFailure.UNAVAILABLE)
        assertEquals(CredentialReadResult.Missing, storage.read(ACCOUNT))
        assertEquals(unavailable, storage.save(ACCOUNT, KEY))
        assertEquals(unavailable, storage.delete(ACCOUNT))
        assertEquals(0, entries.callCount)
        assertEquals(3, warnings.size)
        assertFalse(warnings.any { KEY.reveal() in it })
    }

    /** 驗證系統回報錯誤時依錯誤碼分類，原本的金鑰不變，紀錄只有動作與錯誤碼 */
    @Test
    fun allOperations_系統回報錯誤_依錯誤碼分類而且不記錄金鑰() = runTest {
        // Given
        storage.save(ACCOUNT, KEY)
        val reasons = mapOf(
            CommonStatusCodes.INTERNAL_ERROR to CredentialStorageFailure.FAILED,
            BlockstoreStatusCodes.MAX_SIZE_EXCEEDED to CredentialStorageFailure.FAILED,
            BlockstoreStatusCodes.FEATURE_NOT_SUPPORTED to CredentialStorageFailure.UNAVAILABLE,
            CommonStatusCodes.API_NOT_CONNECTED to CredentialStorageFailure.UNAVAILABLE,
        )

        for ((code, reason) in reasons) {
            warnings.clear()
            entries.failure = ApiException(Status(code))

            // Then
            assertEquals(CredentialReadResult.Failed(reason), storage.read(ACCOUNT))
            assertEquals(CredentialWriteResult.Failed(reason), storage.save(ACCOUNT, SecretText("replaced")))
            assertEquals(CredentialWriteResult.Failed(reason), storage.delete(ACCOUNT))
            assertEquals(3, warnings.size)
            assertTrue(warnings.all { it.endsWith("錯誤碼 $code") })
            assertFalse(warnings.any { "replaced" in it || KEY.reveal() in it })
        }
        assertContentEquals(KEY.reveal().encodeToByteArray(), entries.saved["test.$ACCOUNT"]?.bytes)
    }

    // spectra-scenario: api-key-handling / Block Store is unavailable on Android
    /** 驗證 Google Play services 太舊、沒有 Block Store 的功能時回報不能使用，並留下紀錄 */
    @Test
    fun allOperations_服務的版本太舊_回報不能使用() = runTest {
        // Given
        entries.failure = UnsupportedApiCallException(Feature("blockstore", 1))

        // Then
        val unavailable = CredentialStorageFailure.UNAVAILABLE
        assertEquals(CredentialReadResult.Failed(unavailable), storage.read(ACCOUNT))
        assertEquals(CredentialWriteResult.Failed(unavailable), storage.save(ACCOUNT, KEY))
        assertEquals(CredentialWriteResult.Failed(unavailable), storage.delete(ACCOUNT))
        assertEquals(3, warnings.size)
        assertFalse(warnings.any { KEY.reveal() in it })
    }

    /** 驗證沒有預期的例外也算失敗，而且只記錄種類，例外的文字不寫進紀錄 */
    @Test
    fun allOperations_沒有預期的例外_算失敗而且只記錄種類() = runTest {
        // Given
        entries.failure = IllegalStateException(KEY.reveal())

        // Then
        val failed = CredentialStorageFailure.FAILED
        assertEquals(CredentialReadResult.Failed(failed), storage.read(ACCOUNT))
        assertEquals(CredentialWriteResult.Failed(failed), storage.save(ACCOUNT, KEY))
        assertEquals(CredentialWriteResult.Failed(failed), storage.delete(ACCOUNT))
        assertEquals(3, warnings.size)
        assertTrue(warnings.all { it.endsWith("IllegalStateException") })
        assertFalse(warnings.any { KEY.reveal() in it })
    }

    /** 測試使用的固定值 */
    private companion object {

        /** 帳號名稱 */
        const val ACCOUNT = "anthropic"

        /** 不是真正的金鑰 */
        val KEY = SecretText("unit-test-own-key")
    }
}

/**
 * 替身保存的一筆內容
 *
 * @property bytes 存進來的內容
 * @property isBackedUpToCloud 是否要求備份到雲端
 */
private class SavedEntry(val bytes: ByteArray, val isBackedUpToCloud: Boolean)

/** 把內容放在記憶體的替身，可以指定每次呼叫都失敗 */
private class FakeCredentialEntryStore : CredentialEntryStore {

    /** 目前存著的內容 */
    val saved = mutableMapOf<String, SavedEntry>()

    /** 這台裝置能不能使用 */
    var isUsable = true

    /** 雲端備份是不是端對端加密 */
    var isEncrypted = true

    /** 每次呼叫都丟出的例外；`null` 表示成功 */
    var failure: Exception? = null

    /** 讀寫與查詢加密狀態的總次數 */
    var callCount = 0
        private set

    /**
     * 這台裝置能不能使用
     *
     * @return [isUsable]
     */
    override fun isAvailable(): Boolean = isUsable

    /**
     * 雲端備份是不是端對端加密
     *
     * @return [isEncrypted]
     * @throws Exception 設定了 [failure] 時
     */
    override suspend fun isBackupEndToEndEncrypted(): Boolean {
        call()
        return isEncrypted
    }

    /**
     * 讀取記憶體裡的一筆內容
     *
     * @param key 內容的鍵
     * @return 存過的內容；沒有存過時為 `null`
     * @throws Exception 設定了 [failure] 時
     */
    override suspend fun read(key: String): ByteArray? {
        call()
        return saved[key]?.bytes
    }

    /**
     * 把一筆內容存進記憶體
     *
     * @param key 內容的鍵
     * @param bytes 要存的內容
     * @param isBackedUpToCloud 是否一起備份到雲端
     * @throws Exception 設定了 [failure] 時
     */
    override suspend fun write(
        key: String,
        bytes: ByteArray,
        isBackedUpToCloud: Boolean,
    ) {
        call()
        saved[key] = SavedEntry(bytes, isBackedUpToCloud)
    }

    /**
     * 刪除記憶體裡的一筆內容
     *
     * @param key 內容的鍵
     * @throws Exception 設定了 [failure] 時
     */
    override suspend fun delete(key: String) {
        call()
        saved.remove(key)
    }

    /**
     * 記下一次呼叫
     *
     * @throws Exception 設定了 [failure] 時
     */
    private fun call() {
        callCount += 1
        failure?.let { throw it }
    }
}
