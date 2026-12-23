package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.data.records.CampaignRecords
import com.leoho.buyledger.shared.data.records.OrderRecords
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Instant
import kotlinx.coroutines.test.runTest

/** 對照檔沒有的行為：同一個開團有多筆提醒，以及名稱只差 Unicode 寫法；其餘由 `RepositoryScenariosParity` 驗證 */
class CampaignRepositoryTest {

    @Test
    fun renameCampaign與removeCampaign_訂單的開團名稱是另一種寫法_也會更新() = runTest {
        // Given：「が」的兩種寫法
        val ledger = makeMemoryLedger()
        val repository = CampaignRepository(ledger.handle)
        val order = makeOrder("A0001").copy(campaignNames = listOf("other", "\u304B\u3099"))
        ledger.handle.write { database -> OrderRecords(database).insert(order) }.valueOrFail()

        // When
        repository.renameCampaign(makeCampaign("C1", name = "\u3050"), previousName = "\u304C").valueOrFail()
        val renamed = ledger.fetchCampaignNames()
        repository.removeCampaign("C1", name = "\u304F\u3099").valueOrFail()

        // Then
        assertEquals(listOf("other", "\u3050"), renamed)
        assertEquals(listOf("other"), ledger.fetchCampaignNames())
        assertEquals(emptyList(), repository.fetchCampaigns().valueOrFail())
    }

    @Test
    fun saveReminderLink與removeCampaign_同一個開團有兩筆提醒_更新最早的一筆並全部刪除() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val repository = CampaignRepository(ledger.handle)
        val links = listOf("E1", "E2").map(::makeLink)
        ledger.handle.write { links.forEach(CampaignRecords(it)::insert) }.valueOrFail()

        // When
        repository.saveReminderLink(makeLink("E3")).valueOrFail()
        val storedLinks = ledger.handle.read { CampaignRecords(it).fetchReminderLinks() }.valueOrFail()
        val currentLinks = repository.fetchReminderLinks().valueOrFail()
        val removedEvent = repository.removeCampaign("C1", name = "").valueOrFail()

        // Then
        assertEquals(listOf(makeLink("E3"), makeLink("E2")), storedLinks)
        assertEquals(mapOf("C1" to makeLink("E2")), currentLinks)
        assertEquals("E3", removedEvent)
        assertEquals(emptyMap(), repository.fetchReminderLinks().valueOrFail())
    }

    private suspend fun MemoryLedger.fetchCampaignNames(): List<String> =
        OrderRepository(handle).fetchOrders().valueOrFail().single().campaignNames

    private fun makeLink(eventIdentifier: String) =
        CampaignReminderLink("C1", eventIdentifier, Instant.fromEpochMilliseconds(1_700_000_000_000))
}
