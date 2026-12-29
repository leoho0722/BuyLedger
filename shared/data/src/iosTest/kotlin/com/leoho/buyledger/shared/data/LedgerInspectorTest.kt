@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data

import com.ionspin.kotlin.bignum.decimal.toBigDecimal
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.coremodel.PhotoRef
import com.leoho.buyledger.shared.data.checksum.DatasetChecksum
import com.leoho.buyledger.shared.data.checksum.PhotoCheck
import com.leoho.buyledger.shared.data.records.CampaignRecords
import com.leoho.buyledger.shared.data.records.LookupRecords
import com.leoho.buyledger.shared.data.records.OrderRecords
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.test.runTest
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.time.Clock
import kotlin.time.Instant

/** [LedgerInspector] 的測試 */
class LedgerInspectorTest {

    /** 測試用的暫存帳本 */
    private val ledger = TemporaryLedger()

    /** 測試用的共用資料庫連線 */
    private val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)

    /** 被測試的帳本檢查器 */
    private val inspector = makeLedgerInspector(handle)

    /** 資料庫沒有開啟或已經關閉時，[inspector] 的函式應回傳的失敗原因 */
    private val databaseUnavailable = LedgerFailure(
        kind = LedgerFailureKind.DATABASE_UNAVAILABLE,
        entity = "",
        reference = "",
        field = "",
        diagnosticCode = "databaseUnavailable",
    )

    /** 刪除暫存目錄 */
    @AfterTest
    fun deleteFiles() {
        ledger.delete()
    }

    // region 快照

    /** 驗證一般帳本的快照報告與 compute 的 checksum、實體與逐筆雜湊相同，並列出 TWD 的金額合計 */
    @Test
    fun report_一般帳本的快照_和compute逐欄位相同() = runTest {
        // Given
        handle.create(ledger.location)
        insertLookups()
        save(
            makeOrder("A1").copy(photos = listOf(savePhoto("photo A"))),
            makeOrder("A2", chargedAmount = 200.toBigDecimal()),
        )

        // When
        val report = inspector.report(takeSnapshot(), emptyList())
        val computed = DatasetChecksum(handle).compute(PhotoCheck.CONTENT).valueOrFail()

        // Then
        assertNotNull(report.checksum)
        assertEquals(computed.checksum, report.checksum)
        assertEquals(
            computed.entities.map { RawEntityChecksum(it.entity.storedValue, it.recordCount, it.checksum) },
            report.entities,
        )
        assertEquals(computed.records.map { RawRecordHash(it.entity.storedValue, it.key, it.sha256) }, report.records)
        assertEquals(listOf(RawCurrencyTotal("TWD", 2, "300", "0")), report.controlTotals)
        assertEquals(emptyList(), report.damagedPhotos)
    }

    /** 驗證空帳本的快照報告與 compute 的 checksum 與實體清單相同，且沒有紀錄與金額合計 */
    @Test
    fun report_空帳本的快照_和compute逐欄位相同() = runTest {
        // Given
        handle.create(ledger.location)

        // When
        val report = inspector.report(takeSnapshot(), emptyList())
        val computed = DatasetChecksum(handle).compute(PhotoCheck.SIZE).valueOrFail()

        // Then
        assertEquals(computed.checksum, report.checksum)
        assertEquals(
            computed.entities.map { RawEntityChecksum(it.entity.storedValue, it.recordCount, it.checksum) },
            report.entities,
        )
        assertEquals(emptyList(), report.records)
        assertEquals(emptyList(), report.controlTotals)
        assertEquals(emptyList(), report.damagedPhotos)
    }

    /** 驗證資料庫沒有開啟時，取得快照回傳資料庫無法使用的失敗 */
    @Test
    fun takeSnapshot_資料庫沒有開啟_回傳資料庫無法使用() = runTest {
        // When
        val result = inspector.takeSnapshot()

        // Then
        assertEquals(LedgerSnapshotResult.Failed(databaseUnavailable), result)
    }

    // endregion

    // region 逐欄位雜湊

    /** 驗證字串欄位的雜湊是該欄位在資料集中 JSON 的 SHA-256 */
    @Test
    fun fieldHashes_字串欄位_是該欄位JSON的SHA256() = runTest {
        // Given
        handle.create(ledger.location)
        insertLookups()

        // When
        val records = takeSnapshot().fieldHashes("category", "A")

        // Then
        val hash = RawFieldHash("name", "798640599597df7a8daa32b1132f07850a68b5e71bd295650399a38074f52804")
        assertEquals(listOf(RawRecordFields(listOf(hash))), records)
    }

    /** 驗證訂單只改了備註時，只有備註欄位的雜湊不同 */
    @Test
    fun fieldHashes_訂單只改了備註_只有備註欄位的雜湊不同() = runTest {
        // Given
        handle.create(ledger.location)
        save(makeOrder("A1"))
        val before = takeSnapshot().fieldHashes("order", "A1").single().fields
        handle.write { OrderRecords(it).update(makeOrder("A1").copy(notes = "note")) }.valueOrFail()

        // When
        val after = takeSnapshot().fieldHashes("order", "A1").single().fields

        // Then
        assertEquals(
            listOf(
                "id", "customerName", "customerInitials", "customerTier", "status", "currency", "date", "items",
                "itemCost", "domesticShipping", "internationalShipping", "foreignDomesticShipping", "chargedAmount",
                "cardlessDeductionAmount", "cardlessSupplementAmount", "orderSource", "categories", "paymentMethod",
                "notes", "reconciliationStatus", "campaignNames", "paymentReceiptStatus", "photos",
                "mergedSourceIds", "feeEntries",
            ),
            after.map { it.name },
        )
        assertEquals(listOf("notes"), after.filterNot { it in before }.map { it.name })
    }

    /** 驗證同一個鍵的兩筆提醒各自回傳一筆，且兩者只有提醒時間的雜湊不同 */
    @Test
    fun fieldHashes_同一個鍵的兩筆提醒_回傳兩筆() = runTest {
        // Given
        handle.create(ledger.location)
        insertLookups()

        // When
        val records = takeSnapshot().fieldHashes("campaignReminderLink", "C1/event")

        // Then
        assertEquals(2, records.size)
        val differing = records[1].fields.filterNot { it in records[0].fields }
        assertEquals(listOf("reminderTimestamp"), differing.map { it.name })
    }

    /** 驗證不認得的紀錄種類，或沒有這個鍵的紀錄，都回傳空清單 */
    @Test
    fun fieldHashes_不認得的種類或沒有的鍵_回傳空清單() = runTest {
        // Given
        handle.create(ledger.location)
        insertLookups()
        val snapshot = takeSnapshot()

        // When
        val unknownEntity = snapshot.fieldHashes("unknown", "A")
        val unknownKey = snapshot.fieldHashes("category", "missing")

        // Then
        assertEquals(emptyList(), unknownEntity)
        assertEquals(emptyList(), unknownKey)
    }

    // endregion

    // region 照片與檢查

    /** 驗證照片檔不在時，檢查回傳毀損的照片，報告沒有整體的 checksum，且相關的訂單不列入雜湊 */
    @Test
    fun checkPhotos_照片檔不在_回傳毀損的照片且報告沒有整體的checksum() = runTest {
        // Given
        handle.create(ledger.location)
        val photo = savePhoto("photo A")
        save(makeOrder("A1").copy(photos = listOf(photo)))
        SystemFileSystem.delete(Path(path(photo)))
        val snapshot = takeSnapshot()
        val damaged = listOf(RawPhotoReference("A1", photo.sha256))

        // When
        val result = inspector.checkPhotos(snapshot, PhotoCheck.SIZE)
        val report = inspector.report(snapshot, damaged)

        // Then
        assertEquals(PhotoCheckResult.Checked(damaged), result)
        assertNull(report.checksum)
        assertEquals(damaged, report.damagedPhotos)
        assertEquals(emptyList(), report.records)
    }

    /** 驗證資料庫已經關閉時，檢查照片回傳資料庫無法使用的失敗 */
    @Test
    fun checkPhotos_資料庫已經關閉_回傳資料庫無法使用() = runTest {
        // Given
        handle.create(ledger.location)
        val snapshot = takeSnapshot()
        handle.close()

        // When
        val result = inspector.checkPhotos(snapshot, PhotoCheck.SIZE)

        // Then
        assertEquals(PhotoCheckResult.Failed(databaseUnavailable), result)
    }

    /** 驗證資料庫開啟中時，快速檢查通過 */
    @Test
    fun quickCheck_開啟中的資料庫_通過() = runTest {
        // Given
        handle.create(ledger.location)

        // When
        val result = inspector.quickCheck()

        // Then
        assertEquals(QuickCheckResult.PASSED, result)
    }

    // endregion

    /** 每一種主檔各一筆、一個開團與它的兩筆識別碼相同的提醒 */
    private suspend fun insertLookups() {
        handle
            .write { database ->
                val lookups = LookupRecords(database)
                lookups.insertCategory("A")
                lookups.insert(PaymentMethodInfo("Cash", PaymentMethodFlags(isCardless = true, isBankTransfer = false)))
                lookups.insert(OrderSourceInfo("Shop", emptyList(), emptyList()))
                lookups.insertReconciliationStatus("Done")
                lookups.insert(makeFeeItem("Fee"))
                val campaigns = CampaignRecords(database)
                campaigns.insert(makeCampaign("C1"))
                campaigns.insert(CampaignReminderLink("C1", "event", Instant.fromEpochMilliseconds(1_000)))
                campaigns.insert(CampaignReminderLink("C1", "event", Instant.fromEpochMilliseconds(2_000)))
            }.valueOrFail()
    }

    /**
     * 讀出目前的帳本快照，讀取失敗時測試失敗
     *
     * @return 帳本的快照
     */
    private suspend fun takeSnapshot(): LedgerSnapshot =
        assertIs<LedgerSnapshotResult.Loaded>(inspector.takeSnapshot()).snapshot

    /**
     * 把訂單寫入資料庫，寫入失敗時測試失敗
     *
     * @param orders 要寫入的訂單
     */
    private suspend fun save(vararg orders: LedgerOrder) {
        handle.write { database -> orders.forEach(OrderRecords(database)::insert) }.valueOrFail()
    }

    /**
     * 把內容寫進照片目錄
     *
     * @param content 照片的內容
     * @return 雜湊與大小都和內容相符的 [PhotoRef]
     */
    private fun savePhoto(content: String): PhotoRef {
        val bytes = content.encodeToByteArray()
        return PhotoRef(sha256(bytes), bytes.size.toLong()).also { writeFile(path(it), bytes) }
    }

    /**
     * 依照片的雜湊組成它在照片目錄裡的路徑
     *
     * @param photo 要找路徑的照片
     * @return 照片檔的路徑
     */
    private fun path(photo: PhotoRef) = "${ledger.location.photosDirectory}/${photo.sha256}"
}
