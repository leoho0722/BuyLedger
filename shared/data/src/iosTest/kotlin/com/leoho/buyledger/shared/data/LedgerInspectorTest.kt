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
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertContentEquals
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.time.Clock
import kotlin.time.Instant
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.test.runTest
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem

class LedgerInspectorTest {

    private val ledger = TemporaryLedger()
    private val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)
    private val inspector = makeLedgerInspector(handle, ledger.location)

    private val databaseUnavailable = LedgerFailure(
        kind = LedgerFailureKind.DATABASE_UNAVAILABLE,
        entity = "",
        reference = "",
        field = "",
        diagnosticCode = "databaseUnavailable",
    )

    @AfterTest
    fun deleteFiles() {
        ledger.delete()
    }

    // region 快照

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
            computed.entities.map { RawEntityChecksum(it.entity.rawValue, it.recordCount, it.checksum) },
            report.entities,
        )
        assertEquals(computed.records.map { RawRecordHash(it.entity.rawValue, it.key, it.sha256) }, report.records)
        assertEquals(listOf(RawCurrencyTotal("TWD", 2, "300", "0")), report.controlTotals)
        assertEquals(emptyList(), report.damagedPhotos)
    }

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
            computed.entities.map { RawEntityChecksum(it.entity.rawValue, it.recordCount, it.checksum) },
            report.entities,
        )
        assertEquals(emptyList(), report.records)
        assertEquals(emptyList(), report.controlTotals)
        assertEquals(emptyList(), report.damagedPhotos)
    }

    @Test
    fun takeSnapshot_各種紀錄_依快照的內容回傳() = runTest {
        // Given
        handle.create(ledger.location)
        insertLookups()
        val photoA = savePhoto("photo A")
        val photoB = savePhoto("photo B")
        save(makeOrder("A1").copy(photos = listOf(photoB, photoA)), makeOrder("A2"))

        // When
        val snapshot = takeSnapshot()

        // Then
        assertEquals(2, snapshot.orderCount)
        assertEquals(listOf("A2", "A1"), snapshot.orders(listOf("A2", "missing", "A1")).map { it.id })
        assertEquals(listOf(photoB.sha256, photoA.sha256), snapshot.photoHashes("A1"))
        assertEquals(emptyList(), snapshot.photoHashes("missing"))
        assertEquals(listOf("C1"), snapshot.campaigns.map { it.id })
        assertEquals(listOf("event", "event"), snapshot.reminderLinks.map { it.eventIdentifier })
        assertEquals(listOf("A"), snapshot.categories)
        assertEquals(listOf("Done"), snapshot.reconciliationStatuses)
        assertEquals(
            listOf(RawPaymentMethod("Cash", isCardless = true, isBankTransfer = false)),
            snapshot.paymentMethods,
        )
        assertEquals(listOf("Fee"), snapshot.feeItems.map { it.name })
        assertEquals(listOf(RawOrderSource("Shop", emptyList(), emptyList())), snapshot.orderSources)
    }

    @Test
    fun takeSnapshot_資料庫沒有開啟_回傳資料庫無法使用() = runTest {
        // When
        val result = inspector.takeSnapshot()

        // Then
        assertEquals(LedgerSnapshotResult.Failed(databaseUnavailable), result)
    }

    // endregion

    // region 逐欄位雜湊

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

    @Test
    fun quickCheck_開啟中的資料庫_通過() = runTest {
        // Given
        handle.create(ledger.location)

        // When
        val result = inspector.quickCheck()

        // Then
        assertEquals(QuickCheckResult.PASSED, result)
    }

    @Test
    fun fetchPhotos_略過找不到的照片_其餘依順序回傳() = runTest {
        // Given
        handle.create(ledger.location)
        val photos = listOf("photo A", "photo B", "photo C").map(::savePhoto)
        save(makeOrder("A1").copy(photos = photos))
        SystemFileSystem.delete(Path(path(photos[1])))

        // When
        val failed = inspector.fetchPhotos("A1", excludedHashes = listOf(photos[0].sha256))
        val loaded = inspector.fetchPhotos("A1", excludedHashes = listOf(photos[1].sha256))

        // Then
        val failure = assertIs<OrderPhotosReadResult.Failed>(failed).failure
        assertEquals(LedgerFailureKind.PHOTO_CORRUPTION, failure.kind)
        val expected = listOf(photos[0], photos[2]).map { it.sha256 to path(it) }
        assertEquals(expected, assertIs<OrderPhotosReadResult.Loaded>(loaded).photos.map { it.sha256 to it.path })
    }

    @Test
    fun restorePhoto_交出原本的內容_補回照片檔() = runTest {
        // Given
        handle.create(ledger.location)
        val photo = savePhoto("photo A")
        save(makeOrder("A1").copy(photos = listOf(photo)))
        SystemFileSystem.delete(Path(path(photo)))

        // When
        val result = inspector.restorePhoto(photo.sha256, stage("photo A"))

        // Then
        assertEquals(LedgerWriteResult.Completed, result)
        assertContentEquals("photo A".encodeToByteArray(), readFile(path(photo)))
    }

    @Test
    fun restorePhoto_交出別的內容_回傳內容不符且不動既有的檔案() = runTest {
        // Given
        handle.create(ledger.location)
        val photo = savePhoto("photo A")
        writeFile(path(photo), "damaged".encodeToByteArray())

        // When
        val result = inspector.restorePhoto(photo.sha256, stage("photo B"))

        // Then
        val failure = assertIs<LedgerWriteResult.Failed>(result).failure
        assertEquals(LedgerFailureKind.PHOTO_CONTENT_MISMATCH, failure.kind)
        assertContentEquals("damaged".encodeToByteArray(), readFile(path(photo)))
    }

    // endregion

    /** 每一種主檔各一筆、一個開團與它的兩筆識別碼相同的提醒 */
    private suspend fun insertLookups() {
        handle.write { database ->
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

    private suspend fun takeSnapshot(): LedgerSnapshot =
        assertIs<LedgerSnapshotResult.Loaded>(inspector.takeSnapshot()).snapshot

    private suspend fun save(vararg orders: LedgerOrder) {
        handle.write { database -> orders.forEach(OrderRecords(database)::insert) }.valueOrFail()
    }

    private fun savePhoto(content: String): PhotoRef {
        val bytes = content.encodeToByteArray()
        return PhotoRef(sha256(bytes), bytes.size.toLong()).also { writeFile(path(it), bytes) }
    }

    private fun path(photo: PhotoRef) = "${ledger.location.photosDirectory}/${photo.sha256}"

    /** 把內容寫成暫存檔，回傳它的路徑 */
    private fun stage(content: String): String =
        "${inspector.photoStagingDirectory}/restore".also { writeFile(it, content.encodeToByteArray()) }
}
