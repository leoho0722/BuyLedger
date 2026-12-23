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
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Instant
import kotlinx.coroutines.test.runTest

class CampaignRecordsTest {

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

    @Test
    fun fetchAll_開團日期相同_依日期由新到舊再依編號的位元組順序() = runTest {
        // Given
        val dates = listOf(1L, 2L).map(Instant::fromEpochMilliseconds)
        val campaigns = dates.flatMapIndexed { index, date ->
            listOf("c", "B10", "B2", "a").map { makeCampaign("$it-$index", openDate = date) }
        }
        val ledger = makeMemoryLedger()
        ledger.execute("DROP INDEX CampaignByOpenDate") // 順序要由查詢決定，不能靠索引剛好相同

        // When
        ledger.save(*campaigns.toTypedArray())

        // Then
        val expected = campaigns.sortedWith { a, b ->
            b.openDate.compareTo(a.openDate).takeIf { it != 0 } ?: compareCodePoints(a.id, b.id)
        }
        assertEquals(expected, ledger.fetchCampaigns())
    }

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

    private suspend fun MemoryLedger.save(vararg campaigns: Campaign) {
        handle.write { database -> campaigns.forEach { CampaignRecords(database).insert(it) } }.valueOrFail()
    }

    private suspend fun MemoryLedger.fetchCampaigns(): List<Campaign> =
        handle.read { CampaignRecords(it).fetchAll() }.valueOrFail()
}
