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

    /** 驗證改名與刪除開團時，訂單上寫法不同的開團名稱也會一起更新或移除 */
    @Test
    fun renameCampaign與removeCampaign_訂單的開團名稱是另一種寫法_也會更新() = runTest {
        // Given：「が」的兩種寫法
        val ledger = makeMemoryLedger()
        val repository = makeCampaignRepository(ledger.handle)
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

    // spectra-scenario: shared-ledger-database / Renaming a campaign to another Unicode form
    /** 驗證新名稱只是另一種寫法時，開團保存送出的寫法，訂單上的名稱不變 */
    @Test
    fun renameCampaign_新名稱只是另一種寫法_開團照送出的保存且訂單不變() = runTest {
        // Given：「が」的兩種寫法
        val ledger = makeMemoryLedger()
        val repository = makeCampaignRepository(ledger.handle)
        val order = makeOrder("A0001").copy(campaignNames = listOf("\u304C"))
        ledger.handle.write { database -> OrderRecords(database).insert(order) }.valueOrFail()
        repository.saveCampaign(makeCampaign("C1", name = "\u304C")).valueOrFail()

        // When
        repository.renameCampaign(makeCampaign("C1", name = "\u304B\u3099"), previousName = "\u304C").valueOrFail()

        // Then
        assertEquals(listOf("\u304B\u3099"), repository.fetchCampaigns().valueOrFail().map { it.name })
        assertEquals(listOf("\u304C"), ledger.fetchCampaignNames())
    }

    /** 驗證同一個開團有多筆提醒時，儲存會更新最早寫入的一筆，刪除開團時回傳那一筆的行事曆事件識別碼，並刪掉全部提醒 */
    @Test
    fun saveReminderLink與removeCampaign_同一個開團有兩筆提醒_更新最早的一筆並全部刪除() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val repository = makeCampaignRepository(ledger.handle)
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

    /**
     * 讀取 [MemoryLedger] 中唯一一筆訂單的開團名稱
     *
     * @return 那筆訂單的開團名稱
     */
    private suspend fun MemoryLedger.fetchCampaignNames(): List<String> =
        makeOrderRepository(handle).fetchOrders().valueOrFail().single().campaignNames

    /**
     * 建立開團 `C1` 的提醒，提醒時間固定
     *
     * @param eventIdentifier 行事曆事件的識別碼
     * @return 開團 `C1` 的提醒
     */
    private fun makeLink(eventIdentifier: String) =
        CampaignReminderLink("C1", eventIdentifier, Instant.fromEpochMilliseconds(1_700_000_000_000))
}
