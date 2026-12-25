@file:OptIn(ExperimentalForeignApi::class, ExperimentalUuidApi::class)

package com.leoho.buyledger.shared.debugsupport

import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.LedgerDatasetRepository
import com.leoho.buyledger.shared.data.LedgerRecordCounts
import com.leoho.buyledger.shared.data.LedgerStorageLocation
import com.leoho.buyledger.shared.data.MigrationMetaKey
import com.leoho.buyledger.shared.data.MigrationStateRepository
import com.leoho.buyledger.shared.data.NativeDriverFactory
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.checksum.DatasetChecksum
import com.leoho.buyledger.shared.data.checksum.DatasetReport
import com.leoho.buyledger.shared.data.checksum.PhotoCheck
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlin.test.assertNotNull
import kotlin.time.Clock
import kotlin.time.Instant
import kotlin.uuid.ExperimentalUuidApi
import kotlin.uuid.Uuid
import kotlinx.cinterop.ExperimentalForeignApi
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.test.runTest
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem
import kotlinx.io.files.SystemTemporaryDirectory
import platform.Foundation.NSFileManager

/** 把種子寫進共用資料庫的測試 */
class LedgerSeederTest {

    /** 驗證還沒有資料庫時建立它、寫入種子，並標記為已切換與今天已比對 */
    @Test
    fun seed_還沒有資料庫_寫入種子並標記為已切換() = runTest {
        withSeededLedger {
            // When
            val result = seeder.seed(SeedProfile.MINIMAL_ORDERS)

            // Then
            assertEquals(SeedResult.Seeded, result)
            assertEquals(LedgerRecordCounts(4, 6, 4, 3, 4, 0, 0, 3), counts())
            val now = "1777563000000"
            assertEquals(
                mapOf(
                    MigrationMetaKey.IMPORT_COMPLETED_AT to now,
                    MigrationMetaKey.IMPORT_LAST_OUTCOME to "completed",
                    MigrationMetaKey.PRIMARY_SWITCHED_AT to now,
                    MigrationMetaKey.SHADOW_STARTED_AT to now,
                    MigrationMetaKey.SHADOW_LAST_CHECK_AT to now,
                    MigrationMetaKey.SHADOW_LAST_CHECK_RESULT to "matched",
                ),
                state.values().valueOrFail(),
            )
        }
    }

    /** 驗證沒有資料的組合也標記為已切換，啟動時才不會再匯入 */
    @Test
    fun seed_空的組合_沒有紀錄但標記為已切換() = runTest {
        withSeededLedger {
            // When
            val result = seeder.seed(SeedProfile.EMPTY)

            // Then
            assertEquals(SeedResult.Seeded, result)
            assertEquals(LedgerRecordCounts(0, 0, 0, 0, 0, 0, 0, 0), counts())
            assertNotNull(state.value(MigrationMetaKey.PRIMARY_SWITCHED_AT).valueOrFail())
        }
    }

    /** 驗證已經放過種子的資料庫不會改變，App 重新啟動時才保留測試做過的修改 */
    @Test
    fun seed_已經放過種子_保留原本的內容() = runTest {
        withSeededLedger {
            // Given
            seeder.seed(SeedProfile.MINIMAL_ORDERS)
            val seeded = report()

            // When
            val result = seeder.seed(SeedProfile.FULL_ORDERS)

            // Then
            assertEquals(SeedResult.AlreadySeeded, result)
            assertEquals(seeded, report())
        }
    }

    /** 驗證上一次在標記之前中斷時，清掉寫到一半的種子再寫入 */
    @Test
    fun seed_上一次沒有寫完_只留下這一次的種子() = runTest {
        withSeededLedger {
            // Given
            seeder.seed(SeedProfile.FULL_ORDERS)
            state.update(mapOf(MigrationMetaKey.IMPORT_COMPLETED_AT to null)).valueOrFail()

            // When
            val result = seeder.seed(SeedProfile.PAYMENT_METHOD_CORRECTION)

            // Then
            assertEquals(SeedResult.Seeded, result)
            assertEquals(1, counts().orders)
        }
    }

    /** 驗證照片寫進照片目錄，內容和訂單引用的雜湊相符，暫存目錄也清空 */
    @Test
    fun seed_有照片的組合_照片檔都在而且內容相符() = runTest {
        withSeededLedger {
            // When
            val result = seeder.seed(SeedProfile.PHOTOS)

            // Then
            assertEquals(SeedResult.Seeded, result)
            val report = report()
            assertNotNull(report.checksum)
            assertEquals(emptyList(), report.corruptedPhotos)
            val photos = SystemFileSystem.list(Path(location.photosDirectory))
                .filter { SystemFileSystem.metadataOrNull(it)?.isRegularFile == true }
            assertEquals(5, photos.size)
            assertEquals(emptyList(), SystemFileSystem.list(Path(location.photoStagingDirectory)).toList())
        }
    }

    /** 驗證每個種子組合都寫得進資料庫 */
    @Test
    fun seed_每個組合_都寫入成功() = runTest {
        for (profile in SeedProfile.entries) {
            withSeededLedger {
                // When
                val result = seeder.seed(profile)

                // Then
                assertEquals(SeedResult.Seeded, result, "$profile")
                assertNotNull(report().checksum, "$profile")
            }
        }
    }
}

/** 每個測試各自的暫存資料庫 */
private class SeededLedger {

    /** 這次測試專用的暫存目錄，名稱含隨機的 UUID */
    val root = Path(SystemTemporaryDirectory, "seed-${Uuid.random()}").toString()

    /** 測試用的共用資料庫與照片位置，都在 [root] 底下 */
    val location = LedgerStorageLocation("$root/BuyLedger-shared", "$root/BuyLedger-shared/OrderPhotos")

    /** 固定在 2026-04-30T15:30:00Z 的時鐘 */
    private val clock = object : Clock {
        override fun now() = Instant.parse("2026-04-30T15:30:00Z")
    }

    /** 測試用的共用資料庫連線 */
    private val handle = DatabaseHandle(NativeDriverFactory(), clock, Dispatchers.Default)

    /** 使用 [handle] 的遷移狀態讀寫 */
    val state = MigrationStateRepository(handle)

    /** 被測試的 [LedgerSeeder] */
    val seeder = LedgerSeeder(handle, location, clock)

    /**
     * 讀取每一種紀錄的筆數；讀不到時測試失敗
     *
     * @return 目前的筆數
     */
    suspend fun counts(): LedgerRecordCounts = LedgerDatasetRepository(handle).countRecords().valueOrFail()

    /**
     * 計算含照片內容的 checksum；讀不到時測試失敗
     *
     * @return 目前內容的報告
     */
    suspend fun report(): DatasetReport = DatasetChecksum(handle).compute(PhotoCheck.CONTENT).valueOrFail()

    /** 關閉資料庫並刪除暫存目錄 */
    suspend fun delete() {
        handle.close()
        NSFileManager.defaultManager.removeItemAtPath(root, error = null)
    }
}

/**
 * 在新的暫存資料庫執行 [block]，結束後刪除
 *
 * @param block 在新的測試資料庫裡執行的區塊
 */
private suspend fun withSeededLedger(block: suspend SeededLedger.() -> Unit) {
    val ledger = SeededLedger()
    try {
        ledger.block()
    } finally {
        ledger.delete()
    }
}

/**
 * 取出 [PersistenceResult] 的成功內容；失敗時測試失敗並顯示原因
 *
 * @param T 內容的型別
 * @return 成功時的內容
 */
private fun <T> PersistenceResult<T>.valueOrFail(): T = assertIs<PersistenceResult.Success<T>>(this, "$this").value
