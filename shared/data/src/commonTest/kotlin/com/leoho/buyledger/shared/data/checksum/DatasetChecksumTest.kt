@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data.checksum

import com.ionspin.kotlin.bignum.decimal.toBigDecimal
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.coremodel.PhotoRef
import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.LedgerLifecycleApi
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.TemporaryLedger
import com.leoho.buyledger.shared.data.failureOrFail
import com.leoho.buyledger.shared.data.fileDriverFactory
import com.leoho.buyledger.shared.data.makeCampaign
import com.leoho.buyledger.shared.data.makeFeeItem
import com.leoho.buyledger.shared.data.makeOrder
import com.leoho.buyledger.shared.data.records.CampaignRecords
import com.leoho.buyledger.shared.data.records.LookupRecords
import com.leoho.buyledger.shared.data.records.OrderRecords
import com.leoho.buyledger.shared.data.sha256
import com.leoho.buyledger.shared.data.valueOrFail
import com.leoho.buyledger.shared.data.writeFile
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.time.Clock
import kotlin.time.Duration.Companion.microseconds
import kotlin.time.Instant
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.test.runTest
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem

/** 序列化的寫法由 `shared/fixtures/dataset/` 的對照檔驗證，這裡驗證差異與照片 */
class DatasetChecksumTest {

    private val ledger = TemporaryLedger()
    private val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)
    private val checksum = DatasetChecksum(handle)

    @AfterTest
    fun deleteFiles() {
        ledger.delete()
    }

    // spectra-scenario: ledger-dataset-checksum / A field value changes
    @Test
    fun compute_一筆訂單的金額改變_只有整體與訂單的checksum和那一筆的雜湊不同() = runTest {
        // Given
        handle.create(ledger.location)
        handle.write { database ->
            LookupRecords(database).insertCategory("Tea")
            CampaignRecords(database).insert(makeCampaign("C1"))
        }.valueOrFail()
        val order = makeOrder("A0001", chargedAmount = 100.toBigDecimal())
        save(order, makeOrder("A0002"))
        val before = report()

        // When
        handle.write { OrderRecords(it).delete("A0001") }.valueOrFail()
        save(order.copy(chargedAmount = "100.5".toBigDecimal()))
        val after = report()

        // Then
        assertNotEquals(before.checksum, after.checksum)
        assertEquals(listOf(DatasetEntity.ORDER), (after.entities - before.entities.toSet()).map { it.entity })
        assertEquals(listOf("A0001"), (after.records - before.records.toSet()).map { it.key })
        assertEquals(4, after.records.size)
    }

    // spectra-scenario: ledger-dataset-checksum / Locating a differing order
    @Test
    fun compute_只有一筆訂單的備註不同_只有那一筆的雜湊不同且合計相同() = runTest {
        // Given
        handle.create(ledger.location)
        save(makeOrder("A0001"), makeOrder("A0002"), makeOrder("A0003"))
        val before = report()

        // When
        handle.write { OrderRecords(it).delete("A0002") }.valueOrFail()
        save(makeOrder("A0002").copy(notes = "note"))
        val after = report()

        // Then
        assertEquals(listOf("A0002"), (after.records - before.records.toSet()).map { it.key })
        assertEquals(before.controlTotals, after.controlTotals)
    }

    @Test
    fun lines_每種紀錄的順序都相反_結果相同() {
        // Given
        val names = listOf("a", "B", "\uFF5E", "\uD83C\uDF75")
        val links = names.flatMap { id ->
            listOf(1L, 2L).map { CampaignReminderLink("C", id, Instant.fromEpochMilliseconds(it)) }
        }
        fun dataset(names: List<String>, links: List<CampaignReminderLink>) = LedgerDataset(
            categories = names,
            paymentMethods = names.map { PaymentMethodInfo(it, PaymentMethodFlags(false, false)) },
            orderSources = names.map { OrderSourceInfo(it, emptyList(), emptyList()) },
            reconciliationStatuses = names,
            feeItems = names.map(::makeFeeItem),
            campaigns = names.map { makeCampaign(it) },
            reminderLinks = links,
            orders = names.map { makeOrder(it) },
        )

        // When
        val lines = dataset(names, links).lines()
        val linesInReverse = dataset(names.reversed(), links.reversed()).lines()

        // Then
        assertEquals(lines.map { it.text }, linesInReverse.map { it.text })
        assertEquals(names.sortedBy { it.encodeToByteArray().toHexString() }, lines.take(4).map { it.key })
    }

    @Test
    fun lines_時間有不滿一毫秒的部分_向下捨去() {
        // Given
        val beforeEpoch = Instant.fromEpochMilliseconds(-1) + 1.microseconds
        val dataset = makeDataset(makeOrder("A1", date = beforeEpoch))

        // When
        val line = dataset.lines().single().text

        // Then
        assertEquals("-1", Regex("\"date\":([^,]+)").find(line)?.groupValues?.get(1))
    }

    // region 照片

    // spectra-scenario: ledger-dataset-checksum / A damaged photo file
    @Test
    fun compute_照片內容改變但大小相同_重新計算雜湊時才回報毀損() = runTest {
        // Given
        handle.create(ledger.location)
        val photo = savePhoto("photo A")
        save(makeOrder("A0001").copy(photos = listOf(photo)))
        writeFile(path(photo), "photo B".encodeToByteArray())

        // When
        val bySize = report(PhotoCheck.SIZE)
        val byContent = report(PhotoCheck.CONTENT)

        // Then
        assertEquals(emptyList(), bySize.corruptedPhotos)
        assertNotNull(bySize.checksum)
        assertEquals(listOf(PersistenceFailure.PhotoCorruption("A0001", photo.sha256)), byContent.corruptedPhotos)
        assertNull(byContent.checksum)
    }

    @Test
    fun compute_照片檔的大小不符_兩種檢查都回報毀損() = runTest {
        // Given
        handle.create(ledger.location)
        val photo = savePhoto("photo A")
        save(makeOrder("A0001").copy(photos = listOf(photo)))
        writeFile(path(photo), "photo".encodeToByteArray())

        // When
        val corruptedPhotos = PhotoCheck.entries.map { report(it).corruptedPhotos }

        // Then
        val expected = listOf(PersistenceFailure.PhotoCorruption("A0001", photo.sha256))
        assertEquals(PhotoCheck.entries.map { expected }, corruptedPhotos)
    }

    // spectra-scenario: ledger-dataset-checksum / Two missing photo files
    @Test
    fun compute_十筆訂單有兩筆的照片檔不在_回報兩筆且其餘紀錄仍有雜湊() = runTest {
        // Given
        handle.create(ledger.location)
        handle.write { LookupRecords(it).insertCategory("Tea") }.valueOrFail()
        val photos = (0..9).map { savePhoto("photo $it") }
        save(*photos.mapIndexed { index, photo -> makeOrder("A$index").copy(photos = listOf(photo)) }.toTypedArray())
        val intact = report(PhotoCheck.SIZE)
        listOf(3, 7).forEach { SystemFileSystem.delete(Path(path(photos[it]))) }

        // When
        val report = report(PhotoCheck.SIZE)

        // Then
        assertEquals(
            listOf(3, 7).map { PersistenceFailure.PhotoCorruption("A$it", photos[it].sha256) },
            report.corruptedPhotos,
        )
        assertNull(report.checksum)
        assertEquals(intact.records.filterNot { it.key in setOf("A3", "A7") }, report.records)
        assertEquals(9, report.records.size)
        assertEquals(
            intact.entities.map { if (it.entity == DatasetEntity.ORDER) it.copy(checksum = null) else it },
            report.entities,
        )
        assertEquals(intact.controlTotals, report.controlTotals)
    }

    @Test
    fun compute_兩筆訂單共用的照片檔不在_兩筆都列出且各列一次() = runTest {
        // Given
        handle.create(ledger.location)
        val photo = savePhoto("photo A")
        save(makeOrder("A1").copy(photos = listOf(photo, photo)), makeOrder("A2").copy(photos = listOf(photo)))
        SystemFileSystem.delete(Path(path(photo)))

        // When
        val corruptedPhotos = PhotoCheck.entries.map { report(it).corruptedPhotos }

        // Then
        val expected = listOf("A1", "A2").map { PersistenceFailure.PhotoCorruption(it, photo.sha256) }
        assertEquals(PhotoCheck.entries.map { expected }, corruptedPhotos)
    }

    // endregion

    @Test
    fun compute_資料庫沒有開啟_回傳失敗() = runTest {
        // When
        val failure = checksum.compute(PhotoCheck.SIZE).failureOrFail()

        // Then
        assertEquals(PersistenceFailure.DatabaseUnavailable, failure)
    }

    private suspend fun report(photoCheck: PhotoCheck = PhotoCheck.SIZE): DatasetReport =
        checksum.compute(photoCheck).valueOrFail()

    private suspend fun save(vararg orders: LedgerOrder) {
        handle.write { database -> orders.forEach(OrderRecords(database)::insert) }.valueOrFail()
    }

    private fun savePhoto(content: String): PhotoRef {
        val bytes = content.encodeToByteArray()
        return PhotoRef(sha256(bytes), bytes.size.toLong()).also { writeFile(path(it), bytes) }
    }

    private fun path(photo: PhotoRef) = "${ledger.location.photosDirectory}/${photo.sha256}"

    private fun makeDataset(vararg orders: LedgerOrder) = LedgerDataset(
        categories = emptyList(),
        paymentMethods = emptyList(),
        orderSources = emptyList(),
        reconciliationStatuses = emptyList(),
        feeItems = emptyList(),
        campaigns = emptyList(),
        reminderLinks = emptyList(),
        orders = orders.toList(),
    )
}
