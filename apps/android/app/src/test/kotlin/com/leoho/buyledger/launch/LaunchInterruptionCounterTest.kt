package com.leoho.buyledger.launch

import java.io.File
import kotlin.io.path.createTempDirectory
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** 測試連續中斷次數的保存 */
class LaunchInterruptionCounterTest {

    /** 這個測試自己的目錄 */
    private val directory: File = createTempDirectory("launch-interruptions").toFile()

    /** 次數的檔案，目錄還沒有建立 */
    private val file = File(directory, "no_backup/launch-interruptions.txt")

    /** 受測的計數 */
    private val counter = LaunchInterruptionCounter(file)

    /** 刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        directory.deleteRecursively()
    }

    /** 驗證每次加一都寫進檔案，歸零之後重新計算；沒有紀錄時歸零也算成功 */
    @Test
    fun increment_加兩次再歸零_另一個實例讀到相同的次數() {
        // Given
        val other = LaunchInterruptionCounter(file)

        // When
        repeat(2) { counter.increment() }
        val count = other.read()
        val isReset = counter.reset()

        // Then
        assertEquals(2, count)
        assertTrue(isReset)
        assertEquals(0, other.read())
        assertTrue(counter.reset())
    }

    /** 驗證讀不懂的內容當成沒有中斷過 */
    @Test
    fun read_讀不懂的內容_當成零次() {
        file.parentFile?.mkdirs()
        for (content in listOf("", "三", "-3", "99999999999")) {
            file.writeText(content)
            assertEquals(0, counter.read(), content)
        }
    }
}
