package com.leoho.buyledger.platform

import java.io.File
import java.io.IOException
import kotlin.io.path.createTempDirectory
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith

/** 測試取代檔案時失敗留下的內容 */
class FileSyncTest {

    /** 這個測試自己的目錄 */
    private val directory: File = createTempDirectory("file-sync").toFile()

    /** 刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        directory.deleteRecursively()
    }

    /** 驗證已經寫好暫存檔但不能取代時丟出例外，原本的內容不變，也不留下暫存檔 */
    @Test
    fun replaceContent_不能取代_丟出例外而且不留下暫存檔() {
        // Given
        val target = File(directory, "record")
        // 有內容的目錄不能換成檔案
        File(target, "child").mkdirs()

        // When
        assertFailsWith<IOException> { target.replaceContent("new") }

        // Then
        assertEquals(listOf("record", "record/child"), contents())
    }

    /**
     * 列出 [directory] 裡的檔案與目錄
     *
     * @return 相對的路徑，依名稱排序
     */
    private fun contents(): List<String> = directory
        .walk()
        .drop(1)
        .map { it.relativeTo(directory).path }
        .sorted()
        .toList()
}
