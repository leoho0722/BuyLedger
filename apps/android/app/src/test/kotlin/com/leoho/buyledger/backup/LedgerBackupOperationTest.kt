package com.leoho.buyledger.backup

import com.leoho.buyledger.platform.LedgerPaths
import java.io.File
import java.io.IOException
import kotlin.io.path.createTempDirectory
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse
import kotlin.test.assertSame
import kotlin.test.assertTrue

/** 測試交出檔案之前的判斷；資料庫不存在或是空的，所以不會用到 SQLite */
class LedgerBackupOperationTest {

    /** 這個測試自己的目錄，代替 `filesDir` */
    private val directory: File = createTempDirectory("ledger-backup").toFile()

    /** 帳本的位置，還沒有任何檔案 */
    private val paths = LedgerPaths(directory)

    /** 開啟過帳本的紀錄，還沒有建立 */
    private val openedRecord = File(directory, "ledger-opened")

    /** 刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        directory.deleteRecursively()
    }

    // spectra-scenario: android-backup-and-transfer / Backing up a database without content
    /** 驗證資料庫檔案是空的時中止備份，沒有交出檔案，而且保留還沒併入的 `-wal` */
    @Test
    fun backUp_資料庫檔案是空的_中止備份() {
        // Given
        paths.databaseDirectory.mkdirs()
        paths.databaseFile.writeBytes(ByteArray(0))
        val walFile = File("${paths.databaseFile.path}-wal").apply { writeText("wal") }

        // When / Then
        assertAborts()
        assertEquals("wal", walFile.readText())
    }

    // spectra-scenario: android-backup-and-transfer / Backing up after the database file went missing
    /** 驗證沒有資料庫檔案，但照片或 `-wal` 還在時中止備份，不以沒有帳本的內容取代上一份 */
    @Test
    fun backUp_資料庫檔案不見了但有照片或wal_中止備份() {
        paths.photosDirectory.mkdirs()
        for (leftover in listOf(File(paths.photosDirectory, "photo.jpg"), File("${paths.databaseFile.path}-wal"))) {
            // Given
            leftover.writeText("content")

            // When / Then
            assertAborts()
            assertEquals("content", leftover.readText())
            assertTrue(leftover.delete())
        }
    }

    // spectra-scenario: android-backup-and-transfer / Backing up while the ledger is missing
    /** 驗證開啟過的帳本連同目錄都不見時中止備份，不取代上一份 */
    @Test
    fun backUp_開啟過的帳本不見了_中止備份() {
        // Given
        openedRecord.writeText("")

        // When / Then
        assertAborts()
    }

    // spectra-scenario: android-backup-and-transfer / Backing up before the first launch
    /** 驗證還沒有帳本，只有空的照片目錄與暫存目錄時照常備份 */
    @Test
    fun backUp_還沒有帳本_照常交出檔案() {
        // Given
        File(paths.photosDirectory, "staging").mkdirs()
        var handOverCount = 0

        // When
        LedgerBackupOperation(paths, openedRecord).backUp { handOverCount += 1 }

        // Then
        assertEquals(1, handOverCount)
    }

    /** 驗證交出檔案失敗時，錯誤原樣交給系統 */
    @Test
    fun backUp_交出檔案失敗_丟出原本的錯誤() {
        // Given
        val operation = LedgerBackupOperation(paths, openedRecord)
        val error = IOException()

        // When
        val thrown = assertFailsWith<IOException> { operation.backUp { throw error } }

        // Then
        assertSame(error, thrown)
    }

    /** 確認備份中止，沒有交出檔案 */
    private fun assertAborts() {
        var isHandedOver = false
        assertFailsWith<LedgerBackupAbortedException> {
            LedgerBackupOperation(paths, openedRecord).backUp { isHandedOver = true }
        }
        assertFalse(isHandedOver)
    }
}
