@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data

import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.test.runTest
import java.io.File
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue
import kotlin.time.Clock

/** 測試移開帳本時檔案系統只完成一部分；以檔案權限造成失敗，所以只在電腦上執行 */
class LedgerMoveAsideFailureTest {

    /** 測試用的暫存帳本 */
    private val ledger = TemporaryLedger()

    /** 要移開的帳本 */
    private val location = ledger.nestedLocation("ledger")

    /** 放被移開的帳本的目錄 */
    private val movedAsideDirectory = File(ledger.nestedLocation("moved-aside").databaseDirectory)

    /** 移開後的目錄 */
    private val target = File(movedAsideDirectory, "20261225T000000Z")

    /** 以真實檔案執行的連線 */
    private val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)

    /** 恢復權限後刪除暫存帳本的目錄 */
    @AfterTest
    fun deleteFiles() {
        movedAsideDirectory.setReadable(true)
        ledger.delete()
    }

    /** 驗證目錄已經改名，但沒有寫進儲存裝置時，不回報帳本還在原本的位置；排除原因後以同一個目標接著完成 */
    @Test
    fun moveLedgerAside_改名後無法同步目錄_回報已經移開而且可以接著完成() = runTest {
        // Given：不能讀取的目錄仍可以改名進去，但打不開來同步
        assertEquals(CreateDatabaseResult.Created, handle.create(location))
        assertTrue(movedAsideDirectory.mkdirs())
        assertTrue(movedAsideDirectory.setReadable(false))

        // When
        val interrupted = moveLedgerAside(handle, location, target.path)
        val isRenamed = target.exists()
        val isInPlace = fileExists(location.databaseDirectory)
        assertTrue(movedAsideDirectory.setReadable(true))
        val resumed = moveLedgerAside(handle, location, target.path)

        // Then
        assertTrue(isRenamed)
        assertFalse(isInPlace)
        assertEquals(MoveLedgerAsideResult.DATABASE_NOT_CREATED, interrupted)
        assertEquals(MoveLedgerAsideResult.MOVED, resumed)
        assertEquals(listOf(target.name), movedAsideDirectory.list().orEmpty().toList())
        handle.close()
    }
}
