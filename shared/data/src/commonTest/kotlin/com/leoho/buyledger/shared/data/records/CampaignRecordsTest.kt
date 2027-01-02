package com.leoho.buyledger.shared.data.records

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.compareCodePoints
import com.leoho.buyledger.shared.data.MemoryLedger
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.failureOrFail
import com.leoho.buyledger.shared.data.makeCampaign
import com.leoho.buyledger.shared.data.makeMemoryLedger
import com.leoho.buyledger.shared.data.valueOrFail
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Instant

/** 開團紀錄的寫入與讀出，以記憶體資料庫執行 */
class CampaignRecordsTest {

    /** 驗證有結單日期與沒有結單日期的開團，即使名稱相同，讀回的內容都和寫入的相同 */
    @Test
    fun insert_有無結單日期與同名的開團_讀回的內容相同() = runTest {
        // Given
        val settled = makeCampaign("C1").copy(
            closeDate = Instant.fromEpochMilliseconds(1_700_000_100_001),
            status = CampaignStatus.CLOSED,
            settledDate = Instant.fromEpochMilliseconds(-1),
            notes = "備註",
        )
        val ongoing = makeCampaign("C2", name = settled.name)
        val ledger = makeMemoryLedger()

        // When
        ledger.save(settled, ongoing)

        // Then
        assertEquals(listOf(settled, ongoing), ledger.fetchCampaigns())
    }

    /** 驗證依開團日期由新到舊排列，日期相同時依編號的位元組順序 */
    @Test
    fun fetchAll_開團日期相同_依日期由新到舊再依編號的位元組順序() = runTest {
        // Given
        val dates = listOf(1L, 2L).map(Instant::fromEpochMilliseconds)
        val campaigns = dates.flatMapIndexed { index, date ->
            listOf("c", "B10", "B2", "a").map { makeCampaign("$it-$index", openDate = date) }
        }
        val ledger = makeMemoryLedger()
        ledger.execute("DROP INDEX CampaignByOpenDate") // 順序要由讀取決定，不能靠索引剛好相同

        // When
        ledger.save(*campaigns.toTypedArray())

        // Then
        val expected = campaigns.sortedWith { a, b ->
            b.openDate.compareTo(a.openDate).takeIf { it != 0 } ?: compareCodePoints(a.id, b.id)
        }
        assertEquals(expected, ledger.fetchCampaigns())
    }

    /** 驗證依開團日期由新到舊排列，日期相同時依編號的 code point，不是 UTF-16 碼元 */
    @Test
    fun fetchAll_日期不同與相同_由新到舊再依編號的碼位() = runTest {
        // Given：U+10000 的 UTF-16 碼元排在 U+FF21 之前，碼位排在它之後
        val campaigns = listOf(
            makeCampaign("\uD800\uDC00", openDate = Instant.parse("2026-11-01T00:00:00Z")),
            makeCampaign("B", openDate = Instant.parse("2026-10-01T00:00:00Z")),
            makeCampaign("\uFF21", openDate = Instant.parse("2026-11-01T00:00:00Z")),
            makeCampaign("C", openDate = Instant.parse("2026-12-01T00:00:00Z")),
        )
        val ledger = makeMemoryLedger()
        ledger.execute("DROP INDEX CampaignByOpenDate") // 順序要由讀取決定，不能靠索引剛好相同
        ledger.save(*campaigns.toTypedArray())

        // When
        val identifiers = ledger.fetchCampaigns().map { it.id }

        // Then
        assertEquals(listOf("C", "\uFF21", "\uD800\uDC00", "B"), identifiers)
    }

    /** 驗證狀態讀不懂時，回傳帶有編號與欄位的 [PersistenceFailure.DataCorruption] */
    @Test
    fun fetchAll_狀態讀不懂_回傳帶編號的資料毀損() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        ledger.save(makeCampaign("C1"))
        ledger.execute("UPDATE Campaign SET status = 'x'")

        // When
        val failure = ledger.handle.read { CampaignRecords(it).fetchAll() }.failureOrFail()

        // Then
        assertEquals(PersistenceFailure.DataCorruption("Campaign", "C1", "status"), failure)
    }

    /** 驗證同一個開團有相同的提醒時，每一筆都保存並讀回 */
    @Test
    fun insert_同一個開團有相同的提醒_全部保存() = runTest {
        // Given
        val link = CampaignReminderLink("C1", "event", Instant.fromEpochMilliseconds(5))
        val links = listOf(link, link, link.copy(reminderTimestamp = Instant.fromEpochMilliseconds(4)))
        val ledger = makeMemoryLedger()

        // When
        ledger.handle.write { database -> links.forEach(CampaignRecords(database)::insert) }.valueOrFail()

        // Then
        assertEquals(links, ledger.handle.read { CampaignRecords(it).fetchReminderLinks() }.valueOrFail())
    }

    /**
     * 寫入開團，寫入失敗時測試失敗
     *
     * @param campaigns 要寫入的開團
     */
    private suspend fun MemoryLedger.save(vararg campaigns: Campaign) {
        handle.write { database -> campaigns.forEach { CampaignRecords(database).insert(it) } }.valueOrFail()
    }

    /**
     * 讀出所有開團，讀取失敗時測試失敗
     *
     * @return 讀出的開團，依開團日期由新到舊，日期相同時依編號
     */
    private suspend fun MemoryLedger.fetchCampaigns(): List<Campaign> =
        handle.read { CampaignRecords(it).fetchAll() }.valueOrFail()
}
