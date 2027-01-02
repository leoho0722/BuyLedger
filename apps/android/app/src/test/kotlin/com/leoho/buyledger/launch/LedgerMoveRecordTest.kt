package com.leoho.buyledger.launch

import com.leoho.buyledger.shared.data.LaunchFailureReason
import java.io.File
import kotlin.io.path.createTempDirectory
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

/** 測試移開帳本的紀錄 */
class LedgerMoveRecordTest {

    /** 這個測試自己的目錄 */
    private val directory: File = createTempDirectory("move-record").toFile()

    /** 紀錄檔，上層的目錄還不存在 */
    private val file = File(directory, "no_backup/ledger-move.txt")

    /** 受測的紀錄 */
    private val record = LedgerMoveRecord(file)

    /** 刪除測試建立的檔案 */
    @AfterTest
    fun tearDown() {
        directory.deleteRecursively()
    }

    // spectra-scenario: android-app / The move is interrupted
    /** 驗證寫入的目標與每一種原因在重新啟動之後讀得到，後寫的取代先寫的，而且只留下紀錄檔 */
    @Test
    fun write_寫入目標與原因_新的物件讀到相同的內容() {
        for (reason in LaunchFailureReason.entries) {
            // Given
            val move = LedgerMove("20261224T093015123Z-2", reason)

            // When
            record.write(move)

            // Then
            assertEquals(move, LedgerMoveRecord(file).read())
            assertEquals(
                listOf(file.name),
                file.parentFile
                    ?.list()
                    .orEmpty()
                    .toList(),
            )
        }
    }

    /** 驗證刪除之後沒有紀錄，重複刪除也不會失敗 */
    @Test
    fun delete_已經做完_沒有紀錄() {
        // Given
        record.write(LedgerMove("20261224T093015123Z", LaunchFailureReason.DAMAGED))

        // When
        val results = List(2) { record.delete() }

        // Then
        assertEquals(listOf(true, true), results)
        assertNull(record.read())
    }

    /** 驗證刪不掉時回報失敗，紀錄仍讀得到 */
    @Test
    fun delete_刪不掉_回報失敗() {
        // Given
        val move = LedgerMove("20261224T093015123Z", LaunchFailureReason.DAMAGED)
        record.write(move)
        val recordDirectory = checkNotNull(file.parentFile)
        assertTrue(recordDirectory.setWritable(false))

        // When
        val isDeleted = record.delete()

        // Then
        assertTrue(recordDirectory.setWritable(true))
        assertFalse(isDeleted)
        assertEquals(move, record.read())
    }

    /** 驗證刪除沒有寫進儲存裝置時回報失敗，斷電後紀錄可能再出現，不能當成已經刪除 */
    @Test
    fun delete_無法同步目錄_回報失敗() {
        // Given
        record.write(LedgerMove("20261224T093015123Z", LaunchFailureReason.DAMAGED))
        val recordDirectory = checkNotNull(file.parentFile)
        // 目錄不能讀取時，仍能刪除裡面的檔案，但打不開來同步
        assertTrue(recordDirectory.setReadable(false))

        // When
        val isDeleted = record.delete()

        // Then
        assertTrue(recordDirectory.setReadable(true))
        assertFalse(isDeleted)
        assertFalse(file.exists())
    }

    /** 驗證內容不是目錄名稱，或沒有認得的原因時當作沒有紀錄，不會把帳本移到其他位置 */
    @Test
    fun read_內容不是目錄名稱與原因_當作沒有紀錄() {
        // Given
        checkNotNull(file.parentFile).mkdirs()
        val contents = listOf(
            "",
            "../BuyLedger-shared\nDAMAGED",
            "/data\nDAMAGED",
            "a/b\nDAMAGED",
            "20261224T093015123Z",
            "20261224T093015123Z\nOTHER",
        )

        // When
        val moves = contents.mapNotNull { content ->
            file.writeText(content)
            record.read()
        }

        // Then
        assertEquals(emptyList(), moves)
    }
}
