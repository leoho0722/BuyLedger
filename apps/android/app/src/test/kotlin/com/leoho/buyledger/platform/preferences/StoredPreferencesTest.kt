package com.leoho.buyledger.platform.preferences

import java.io.File
import kotlin.io.path.createTempDirectory
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.time.Duration.Companion.milliseconds
import kotlinx.coroutines.runBlocking

/** 測試偏好設定的讀寫與存檔；一個 [PreferencesFile] 代表執行 App 一次 */
class StoredPreferencesTest {

    /** 這個測試自己的目錄 */
    private val directory: File = createTempDirectory("preferences").toFile()

    /** 偏好設定檔 */
    private val file = File(directory, "user.preferences_pb")

    /** 刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        directory.deleteRecursively()
    }

    /** 驗證寫入之後立刻讀得到，重新開啟 App 時一建立就讀得到三種型別的值 */
    @Test
    fun set_重新開啟之後_一建立就讀得到(): Unit = runBlocking {
        // Given
        val firstLaunch = PreferencesFile(file)
        val valueBeforeSaving = firstLaunch.preferences["currency"]

        // When
        firstLaunch.preferences["currency"] = "JPY"
        firstLaunch.preferences["goal"] = 0.07
        firstLaunch.preferences["isLocked"] = true
        val valueRightAfterSaving = firstLaunch.preferences["currency"]
        firstLaunch.awaitSaved { it.size == 3 }
        firstLaunch.close()
        val secondLaunch = PreferencesFile(file)
        val reopened = listOf("currency", "goal", "isLocked").map { secondLaunch.preferences[it] }
        secondLaunch.close()

        // Then
        assertNull(valueBeforeSaving)
        assertEquals("JPY", valueRightAfterSaving)
        assertEquals(listOf<Any?>("JPY", 0.07, true), reopened)
    }

    /** 驗證開啟時讀不到檔案的話，之後只存更改過的設定，沒有蓋掉原本保存的其他設定 */
    @Test
    fun set_開啟時讀不到檔案_保留原本保存的其他設定(): Unit = runBlocking {
        // Given
        val firstLaunch = PreferencesFile(file)
        firstLaunch.preferences["isLocked"] = true
        firstLaunch.preferences["currency"] = "JPY"
        firstLaunch.awaitSaved { it.size == 2 }
        firstLaunch.close()

        // When
        val secondLaunch = PreferencesFile(file, isReadFailing = true)
        val valueWithoutFile = secondLaunch.preferences["isLocked"]
        secondLaunch.preferences["currency"] = "KRW"
        val saved = secondLaunch.awaitSaved { it["currency"] == "KRW" }
        secondLaunch.close()

        // Then
        assertNull(valueWithoutFile)
        assertEquals(mapOf("isLocked" to true, "currency" to "KRW"), saved)
        assertEquals(1, secondLaunch.warnings.size)
    }

    /** 驗證開啟時讀不到檔案的話先使用代替的值，寫入和目前相同的值不存檔，改掉之後仍可以改回來 */
    @Test
    fun set_開啟時讀不到檔案_使用代替的值而且可以改回來(): Unit = runBlocking {
        // Given
        val firstLaunch = PreferencesFile(file)
        firstLaunch.preferences["isLocked"] = true
        firstLaunch.awaitSaved { it.isNotEmpty() }
        firstLaunch.close()
        val valuesWithoutFile = mapOf<String, Any>("isLocked" to false, "currency" to "TWD")
        val secondLaunch = PreferencesFile(file, valuesWithoutFile, isReadFailing = true)
        val valueWithoutFile = secondLaunch.preferences["isLocked"]

        // When
        secondLaunch.preferences["isLocked"] = false
        secondLaunch.preferences["currency"] = "JPY"
        val saved = secondLaunch.awaitSaved { it["currency"] == "JPY" }
        secondLaunch.preferences["currency"] = "TWD"
        val valueAfterRestoring = secondLaunch.preferences["currency"]
        secondLaunch.close()

        // Then
        assertEquals(false, valueWithoutFile)
        assertEquals(mapOf("isLocked" to true, "currency" to "JPY"), saved)
        assertEquals("TWD", valueAfterRestoring)
    }

    /** 驗證存檔失敗時 App 照常使用新的值，下一次更改時一起存檔 */
    @Test
    fun set_存檔失敗_下一次更改時一起存檔(): Unit = runBlocking {
        // Given
        val launch = PreferencesFile(file, isWriteFailing = true)
        launch.preferences["currency"] = "JPY"
        launch.awaitWarnings(count = 1)

        // When
        val valueAfterFailure = launch.preferences["currency"]
        launch.isWriteFailing = false
        launch.preferences["isLocked"] = true
        val saved = launch.awaitSaved { it.isNotEmpty() }
        launch.close()

        // Then
        assertEquals("JPY", valueAfterFailure)
        assertEquals(mapOf("currency" to "JPY", "isLocked" to true), saved)
    }

    /** 驗證存檔失敗之後沒有其他更改時，隔一段時間自己再存，下次開啟 App 才不會變回舊的設定 */
    @Test
    fun set_存檔失敗而且沒有其他更改_自己再存一次(): Unit = runBlocking {
        // Given
        val launch = PreferencesFile(file, isWriteFailing = true, retryDelay = 1.milliseconds)
        launch.preferences["isLocked"] = true
        launch.awaitWarnings(count = 2)

        // When
        launch.isWriteFailing = false
        val saved = launch.awaitSaved { it.isNotEmpty() }
        launch.close()

        // Then
        assertEquals(mapOf<String, Any>("isLocked" to true), saved)
    }

    /** 驗證存檔途中結束工作時不會互相等待；兩者的先後不固定，所以重複執行 */
    @Test
    fun close_存檔途中結束_不會卡住(): Unit = runBlocking {
        repeat(300) { index ->
            val launch = PreferencesFile(File(directory, "$index.preferences_pb"))
            launch.preferences["currency"] = "JPY"
            // 沒有在時限內結束時丟出例外
            launch.close()
        }
    }
}
