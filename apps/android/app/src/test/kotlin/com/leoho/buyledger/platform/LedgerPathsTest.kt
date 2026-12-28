package com.leoho.buyledger.platform

import com.leoho.buyledger.shared.bridge.SharedConfiguration
import com.leoho.buyledger.shared.data.LedgerStorageLocation
import java.io.File
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse

/** 測試帳本在 App 私有儲存空間的位置 */
class LedgerPathsTest {

    /** 驗證資料庫放在自己的目錄，照片放在它裡面，時間使用系統時間 */
    @Test
    fun toSharedConfiguration_給定filesDir_資料庫有自己的目錄而且照片在裡面() {
        // Given
        val paths = LedgerPaths(File("/files"))

        // When
        val configuration = paths.toSharedConfiguration(allowsCustomAiModels = true)

        // Then
        val expected = SharedConfiguration(
            databaseDirectory = "/files/BuyLedger-shared",
            photosDirectory = "/files/BuyLedger-shared/OrderPhotos",
            clockEpochMillis = null,
            allowsCustomAiModels = true,
        )
        assertEquals(expected, configuration)
    }

    /** 驗證啟動準備開啟的位置和共用模組的設定相同，資料庫檔案在自己的目錄裡 */
    @Test
    fun toStorageLocation_給定filesDir_和共用模組的設定相同() {
        // Given
        val paths = LedgerPaths(File("/files"))
        val configuration = paths.toSharedConfiguration(allowsCustomAiModels = false)

        // When
        val location = paths.toStorageLocation()

        // Then
        assertEquals(LedgerStorageLocation(configuration.databaseDirectory, configuration.photosDirectory), location)
        assertEquals(File("/files/BuyLedger-shared/BuyLedger-shared.db"), paths.databaseFile)
    }

    /** 驗證移開的帳本不在資料庫的目錄裡，之後再移開一次時不會跟著被移走 */
    @Test
    fun movedAsideDirectory_給定filesDir_不在資料庫的目錄裡() {
        // Given
        val paths = LedgerPaths(File("/files"))

        // When
        val directory = paths.movedAsideDirectory

        // Then
        assertEquals(File("/files/LedgerMovedAside"), directory)
        assertFalse(directory.startsWith(paths.databaseDirectory))
    }
}
