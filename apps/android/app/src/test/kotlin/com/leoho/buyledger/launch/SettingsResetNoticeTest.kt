package com.leoho.buyledger.launch

import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import java.io.File
import kotlin.io.path.createTempDirectory
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

/** 測試偏好設定恢復成預設值之後要不要說明；一個物件代表執行 App 一次 */
class SettingsResetNoticeTest {

    /** 這個測試自己的目錄 */
    private val directory: File = createTempDirectory("settings-reset").toFile()

    /** 重設過的紀錄 */
    private val record = File(directory, "settings-reset")

    /** 刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        directory.deleteRecursively()
    }

    /** 驗證沒有重設過時不說明 */
    @Test
    fun isNeeded_沒有紀錄_不說明() {
        assertFalse(makeNotice().isNeeded.value)
    }

    // spectra-scenario: android-app / The process ends before the settings reset notice is acknowledged
    /** 驗證還沒看過就結束時下次仍說明，看過之後不再說明，之後的執行也是 */
    @Test
    fun acknowledge_看過說明_之後不再說明() {
        // Given
        assertTrue(record.createNewFile())

        // When
        val isNeededBeforeAcknowledging = makeNotice().isNeeded.value
        val notice = makeNotice()
        val isStillNeeded = notice.isNeeded.value
        notice.acknowledge()

        // Then
        assertTrue(isNeededBeforeAcknowledging)
        assertTrue(isStillNeeded)
        assertFalse(notice.isNeeded.value)
        assertFalse(makeNotice().isNeeded.value)
    }

    /** 驗證紀錄刪不掉時這次仍可以繼續，下次再說明一次 */
    @Test
    fun acknowledge_紀錄刪不掉_這次繼續而下次再說明() {
        // Given
        // 目錄裡還有檔案時刪不掉
        assertTrue(File(record, "child").mkdirs())
        val notice = makeNotice()

        // When
        notice.acknowledge()

        // Then
        assertEquals(listOf(false, true), listOf(notice, makeNotice()).map { it.isNeeded.value })
    }

    /**
     * 建立這次執行使用的物件
     *
     * @return 立刻在目前的執行緒刪除紀錄的物件
     */
    private fun makeNotice() =
        SettingsResetNotice(record, CoroutineScope(Dispatchers.Unconfined), Dispatchers.Unconfined)
}
