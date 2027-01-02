@file:OptIn(ExperimentalForeignApi::class, ExperimentalUuidApi::class)

package com.leoho.buyledger.shared.debugsupport

import com.leoho.buyledger.shared.coremodel.LocalizedStandardNameCollator
import com.leoho.buyledger.shared.data.CampaignRepository
import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.LedgerDatasetRepository
import com.leoho.buyledger.shared.data.LedgerRecordCounts
import com.leoho.buyledger.shared.data.LedgerStorageLocation
import com.leoho.buyledger.shared.data.LookupRepository
import com.leoho.buyledger.shared.data.NativeDriverFactory
import com.leoho.buyledger.shared.data.OrderRepository
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.makeLedgerWriter
import kotlinx.cinterop.ExperimentalForeignApi
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.test.runTest
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem
import kotlinx.io.files.SystemTemporaryDirectory
import platform.Foundation.NSFileManager
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlin.time.Clock
import kotlin.time.Instant
import kotlin.uuid.ExperimentalUuidApi
import kotlin.uuid.Uuid

/** 把種子寫進共用資料庫的測試 */
class LedgerSeederTest {

    // spectra-scenario: ui-test-launch-harness / A default UI test launch
    /** 驗證還沒有資料庫時建立它並寫入種子 */
    @Test
    fun seed_還沒有資料庫_建立並寫入種子() = runTest {
        withTestLedger {
            // When
            val result = seeder.seed(SeedProfile.MINIMAL_ORDERS)

            // Then
            assertEquals(SeedResult.Seeded, result)
            assertEquals(LedgerRecordCounts(4, 6, 4, 3, 4, 0, 0, 3), counts())
        }
    }

    /** 驗證沒有資料的組合只建立資料庫，沒有任何紀錄 */
    @Test
    fun seed_空的組合_沒有紀錄() = runTest {
        withTestLedger {
            // When
            val result = seeder.seed(SeedProfile.EMPTY)

            // Then
            assertEquals(SeedResult.Seeded, result)
            assertEquals(LedgerRecordCounts(0, 0, 0, 0, 0, 0, 0, 0), counts())
        }
    }

    /** 驗證已經放過種子的資料庫不會改變，App 重新啟動時才保留測試做過的修改 */
    @Test
    fun seed_已經放過種子_保留測試做過的修改() = runTest {
        withTestLedger {
            // Given
            seeder.seed(SeedProfile.MINIMAL_ORDERS)
            val removedId = content().orders.first().id
            orders.removeOrder(removedId).valueOrFail()
            val edited = content()

            // When
            val result = seeder.seed(SeedProfile.FULL_ORDERS)

            // Then
            assertEquals(SeedResult.AlreadySeeded, result)
            assertEquals(2, edited.orders.size)
            assertEquals(edited, content())
        }
    }

    /** 驗證只剩一種紀錄時也視為放過種子，不會再寫入 */
    @Test
    fun seed_只有一個商品類別_保留原本的內容() = runTest {
        withTestLedger {
            // Given
            seeder.seed(SeedProfile.EMPTY)
            assertEquals(ContentWriteResult.Written, writer.putCategory("精品"))

            // When
            val result = seeder.seed(SeedProfile.FULL_ORDERS)

            // Then
            assertEquals(SeedResult.AlreadySeeded, result)
            assertEquals(LedgerRecordCounts(1, 0, 0, 0, 0, 0, 0, 0), counts())
        }
    }

    /** 驗證照片寫進照片目錄，訂單引用的每一張都讀得到，暫存目錄也清空 */
    @Test
    fun seed_有照片的組合_照片檔都在() = runTest {
        withTestLedger {
            // When
            val result = seeder.seed(SeedProfile.PHOTOS)

            // Then
            assertEquals(SeedResult.Seeded, result)
            val referencedPaths = content()
                .orders
                .flatMap { orders.fetchPhotoFiles(it.id).valueOrFail() }
                .map { it.path }
                .toSet()
            val photos = SystemFileSystem
                .list(Path(location.photosDirectory))
                .filter { SystemFileSystem.metadataOrNull(it)?.isRegularFile == true }
                .map { it.toString() }
            assertEquals(5, photos.size)
            assertEquals(photos.toSet(), referencedPaths)
            assertEquals(emptyList(), SystemFileSystem.list(Path(location.photoStagingDirectory)).toList())
        }
    }

    /** 驗證每個種子組合都寫得進資料庫，也讀得回來 */
    @Test
    fun seed_每個組合_都寫入成功() = runTest {
        for (profile in SeedProfile.entries) {
            withTestLedger {
                // When
                val result = seeder.seed(profile)

                // Then
                assertEquals(SeedResult.Seeded, result, "$profile")
                assertEquals(counts().orders, content().orders.size, "$profile")
            }
        }
    }
}

/** 每個測試各自的暫存資料庫 */
private class SeederTestLedger {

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

    /** 三個 repository 共用的寫入器 */
    private val ledgerWriter = makeLedgerWriter(handle, Dispatchers.Default)

    /** 開團的 repository */
    private val campaigns = CampaignRepository(handle, ledgerWriter)

    /** 主檔的 repository */
    private val lookups = LookupRepository(handle, ledgerWriter, LocalizedStandardNameCollator())

    /** 訂單的 repository，用來模擬測試做過的修改與讀取照片 */
    val orders = OrderRepository(handle, ledgerWriter)

    /** 在種子之外寫入內容 */
    val writer = makeContentWriter(handle, orders, campaigns, lookups)

    /** 被測試的 [LedgerSeeder] */
    val seeder = LedgerSeeder(handle, location, clock)

    /**
     * 讀取每一種紀錄的筆數；讀不到時測試失敗
     *
     * @return 目前的筆數
     */
    suspend fun counts(): LedgerRecordCounts = LedgerDatasetRepository(handle).countRecords().valueOrFail()

    /**
     * 讀取照片以外的全部內容；讀不到時測試失敗
     *
     * @return 帳本目前的內容
     */
    suspend fun content(): LedgerContent =
        assertIs<ContentReadResult.Loaded>(makeContentReader(orders, campaigns, lookups).read()).content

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
private suspend fun withTestLedger(block: suspend SeederTestLedger.() -> Unit) {
    val ledger = SeederTestLedger()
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
