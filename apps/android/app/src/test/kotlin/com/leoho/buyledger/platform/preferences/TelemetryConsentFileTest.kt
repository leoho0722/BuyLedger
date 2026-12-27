package com.leoho.buyledger.platform.preferences

import com.leoho.buyledger.shared.capabilities.TelemetryConsent
import java.io.File
import java.io.IOException
import kotlin.io.path.createTempDirectory
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** 測試收集紀錄的選擇怎麼保存；一個 [TelemetryConsentFile] 代表執行 App 一次 */
class TelemetryConsentFileTest {

    /** 這個測試自己的目錄 */
    private val directory: File = createTempDirectory("telemetry-consent").toFile()

    /** 保存選擇的檔案 */
    private val file = File(directory, "datastore/telemetry-consent")

    /** 寫進 log 的內容 */
    private val warnings = mutableListOf<String>()

    /** 刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        directory.deleteRecursively()
    }

    /** 驗證還沒選擇時沒有值，每一種選擇返回之後就讀得到，重新開啟 App 也相同 */
    @Test
    fun change_每一種選擇_重新開啟之後相同() {
        // Given
        val valueBeforeChoosing = open().value

        // When
        val values = listOf(granted, denied, granted, TelemetryConsent.UNDECIDED.storedValue).map { choice ->
            val current = open().apply { change(choice) }
            choice to listOf(current.value, open().value)
        }

        // Then
        assertNull(valueBeforeChoosing)
        values.forEach { (choice, saved) -> assertEquals(listOf<String?>(choice, choice), saved) }
        assertEquals(emptyList(), warnings)
    }

    // spectra-scenario: telemetry-transparency / A choice that was not saved is asked again
    /** 驗證同意寫不進檔案時丟出例外，原本的選擇不變，重新開啟 App 也相同 */
    @Test
    fun change_同意寫不進去_丟出例外而且保留原本的選擇() {
        for (original in listOf(null, denied)) {
            // Given
            original?.let { open().change(it) }
            val consent = open()
            blockWriting()

            // When
            assertFailsWith<IOException> { consent.change(granted) }

            // Then
            assertEquals(original, consent.value)
            assertEquals(original, open().value)

            allowWriting()
        }
    }

    /** 驗證同意已經換進檔案但沒有寫進儲存裝置時丟出例外，重新開啟 App 時沒有同意 */
    @Test
    fun change_同意無法同步目錄_重新開啟之後沒有同意() {
        // Given
        open().change(denied)
        val consent = open()
        val parent = checkNotNull(file.parentFile)
        // 目錄不能讀取時，仍能換掉裡面的檔案，但打不開來同步
        assertTrue(parent.setReadable(false))

        // When
        assertFailsWith<IOException> { consent.change(granted) }

        // Then
        assertTrue(parent.setReadable(true))
        assertEquals(denied, consent.value)
        assertNull(open().value)
    }

    // spectra-scenario: telemetry-transparency / The user turns the collection off and the choice cannot be stored
    /** 驗證撤回同意時，寫不進新的選擇也立刻生效；重新開啟 App 時沒有同意，會再詢問一次 */
    @Test
    fun change_撤回同意而且寫不進去_重新開啟之後沒有同意() {
        // Given
        open().change(granted)
        val consent = open()
        blockWriting()

        // When
        consent.change(denied)

        // Then
        assertEquals(denied, consent.value)
        assertNull(open().value)
        assertEquals(1, warnings.size)
    }

    /** 驗證讀不到檔案時當成還沒選擇，並記下失敗 */
    @Test
    fun init_讀不到檔案_沒有選擇() {
        // Given
        assertEquals(true, file.mkdirs())

        // When
        val value = open().value

        // Then
        assertNull(value)
        assertEquals(1, warnings.size)
    }

    /**
     * 開啟檔案，等於重新執行 App
     *
     * @return 已經讀過檔案的選擇
     */
    private fun open() = TelemetryConsentFile(file) { message, _ -> warnings += message }

    /** 讓寫入失敗而刪除成功，和空間不足時相同：新的內容先寫進暫存檔，同名的目錄讓它開不起來 */
    private fun blockWriting() {
        assertEquals(true, File("${file.path}.tmp/child").mkdirs())
    }

    /** 恢復成可以寫入 */
    private fun allowWriting() {
        assertEquals(true, File("${file.path}.tmp").deleteRecursively())
    }

    /** 選擇保存的字串 */
    private companion object {

        /** 同意 */
        val granted = TelemetryConsent.GRANTED.storedValue

        /** 不同意 */
        val denied = TelemetryConsent.DENIED.storedValue
    }
}
