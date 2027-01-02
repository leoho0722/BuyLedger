package com.leoho.buyledger.platform.credentials

import android.content.Context
import androidx.test.platform.app.InstrumentationRegistry
import com.leoho.buyledger.shared.capabilities.CredentialReadResult
import com.leoho.buyledger.shared.capabilities.CredentialStorageFailure
import com.leoho.buyledger.shared.capabilities.CredentialWriteResult
import com.leoho.buyledger.shared.capabilities.SecretText
import com.leoho.buyledger.testing.namesOfFilesContaining
import kotlinx.coroutines.runBlocking
import org.junit.Assume.assumeTrue
import java.io.File
import java.util.UUID
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** 測試在裝置上真的存取 Block Store；使用自己的鍵，不碰使用者的金鑰 */
class BlockstoreCredentialEntryStoreTest {

    /** 受測 App 的 context */
    private val context: Context = InstrumentationRegistry.getInstrumentation().targetContext

    /** App 自己的全部檔案 */
    private val appData = File(context.applicationInfo.dataDir)

    /** 這次測試自己的鍵 */
    private val keyPrefix = "${context.packageName}.tests.${UUID.randomUUID()}."

    /** 受測的存放位置 */
    private val entries = BlockstoreCredentialEntryStore(context)

    /** 受測的實作 */
    private val storage = DeviceCredentialStorage(entries, keyPrefix, logWarning = {})

    /** 刪除測試存的內容 */
    @AfterTest
    fun tearDown() {
        runBlocking { storage.delete(ACCOUNT) }
    }

    // spectra-scenario: api-key-handling / The saved key is kept in Block Store on Android
    /** 驗證儲存、更換與清除都反映在下一次讀取，而且 App 自己的檔案沒有金鑰 */
    @Test
    fun allOperations_真正的服務_讀回最後的內容而且檔案沒有金鑰() = runBlocking {
        // Given
        assumeTrue(
            "這台裝置沒有可用的 Google Play services，或版本太舊",
            storage.delete(ACCOUNT) != CredentialWriteResult.Failed(CredentialStorageFailure.UNAVAILABLE),
        )
        assertEquals(CredentialReadResult.Missing, storage.read(ACCOUNT))

        // When
        val results = listOf(FIRST, SECOND).map { storage.save(ACCOUNT, SecretText(it)) }

        // Then
        assertTrue(results.all { it == CredentialWriteResult.Succeeded })
        assertEquals(CredentialReadResult.Found(SecretText(SECOND)), storage.read(ACCOUNT))
        assertEquals(emptyList(), listOf(FIRST, SECOND).flatMap { appData.namesOfFilesContaining(it) })

        // When
        val deletion = storage.delete(ACCOUNT)

        // Then
        assertEquals(CredentialWriteResult.Succeeded, deletion)
        assertEquals(CredentialReadResult.Missing, storage.read(ACCOUNT))
        assertEquals(CredentialWriteResult.Succeeded, storage.delete(ACCOUNT))
    }

    /** 測試使用的固定值 */
    private companion object {

        /** 帳號名稱 */
        const val ACCOUNT = "anthropic"

        /** 第一次存的內容，不是真正的金鑰 */
        const val FIRST = "instrumented-test-key-first"

        /** 第二次存的內容，不是真正的金鑰 */
        const val SECOND = "instrumented-test-key-second"
    }
}
