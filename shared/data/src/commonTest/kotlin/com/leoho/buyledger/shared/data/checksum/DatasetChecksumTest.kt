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
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.test.runTest
import kotlinx.io.files.Path
import kotlinx.io.files.SystemFileSystem
import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNotEquals
import kotlin.test.assertNotNull
import kotlin.test.assertNull
import kotlin.time.Clock
import kotlin.time.Duration.Companion.microseconds
import kotlin.time.Instant

/** 序列化的寫法由 `shared/fixtures/dataset/` 的對照檔驗證，這裡驗證差異與照片 */
class DatasetChecksumTest {

    /** 每個測試各自的暫存帳本，[deleteFiles] 會刪除它 */
    private val ledger = TemporaryLedger()

    /** 以真實檔案開啟的 [DatabaseHandle]，時間用系統時鐘 */
    private val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)

    /** 以 [handle] 計算 checksum 的 [DatasetChecksum] */
    private val checksum = DatasetChecksum(handle)

    /** 刪除測試產生的暫存帳本 */
    @AfterTest
    fun deleteFiles() {
        ledger.delete()
    }

    // spectra-scenario: ledger-dataset-checksum / A field value changes
    /** 驗證一筆訂單的金額改變時，只有整體與訂單的 checksum，以及那一筆的雜湊不同 */
    @Test
    fun compute_一筆訂單的金額改變_只有整體與訂單的checksum和那一筆的雜湊不同() = runTest {
        // Given
        handle.create(ledger.location)
        handle
            .write { database ->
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
    /** 驗證只有一筆訂單的備註不同時，只有那一筆的雜湊不同，依幣別的合計相同 */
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

    /** 驗證每種紀錄的輸入順序都相反時，產生的行相同，且類別依名稱的位元組順序排列 */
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

    /** 驗證日期不滿一毫秒的部分向下捨去，早於紀元的時間也一樣 */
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
    /** 驗證照片內容改變但大小相同時，只有重新計算雜湊的檢查才回報毀損 */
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

    /** 驗證照片檔的大小不符時，兩種檢查都回報毀損 */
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
    /** 驗證十筆訂單中有兩筆的照片檔不在時，只回報這兩筆，其餘紀錄仍有雜湊 */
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

    /** 驗證兩筆訂單共用的照片檔不在時，兩筆訂單都列出，且各列一次 */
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

    /** 驗證資料庫沒有開啟時，計算失敗且原因是 [PersistenceFailure.DatabaseUnavailable] */
    @Test
    fun compute_資料庫沒有開啟_回傳失敗() = runTest {
        // When
        val failure = checksum.compute(PhotoCheck.SIZE).failureOrFail()

        // Then
        assertEquals(PersistenceFailure.DatabaseUnavailable, failure)
    }

    /**
     * 計算帳本的 checksum，計算失敗時測試失敗
     *
     * @param photoCheck 怎麼檢查照片檔
     * @return 計算的 [DatasetReport]
     */
    private suspend fun report(photoCheck: PhotoCheck = PhotoCheck.SIZE): DatasetReport =
        checksum.compute(photoCheck).valueOrFail()

    /**
     * 把訂單寫入資料庫，寫入失敗時測試失敗
     *
     * @param orders 要寫入的訂單
     */
    private suspend fun save(vararg orders: LedgerOrder) {
        handle.write { database -> orders.forEach(OrderRecords(database)::insert) }.valueOrFail()
    }

    /**
     * 寫入照片檔，檔名是內容的雜湊
     *
     * @param content 照片的內容
     * @return 照片的雜湊與大小
     */
    private fun savePhoto(content: String): PhotoRef {
        val bytes = content.encodeToByteArray()
        return PhotoRef(sha256(bytes), bytes.size.toLong()).also { writeFile(path(it), bytes) }
    }

    /**
     * 取得照片檔的路徑
     *
     * @param photo 照片
     * @return 照片目錄底下、檔名是雜湊的路徑
     */
    private fun path(photo: PhotoRef) = "${ledger.location.photosDirectory}/${photo.sha256}"

    /**
     * 建立只有訂單的資料集，其他種類都是空的
     *
     * @param orders 資料集中的訂單
     * @return 只包含 [orders] 的 [LedgerDataset]
     */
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
