package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.data.records.CampaignRecords
import com.leoho.buyledger.shared.data.records.OrderRecords
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.time.Instant
import kotlinx.coroutines.test.runTest

/** 對照檔沒有的行為：同一個開團有多筆提醒，以及名稱只差 Unicode 寫法；其餘由 `RepositoryScenariosParity` 驗證 */
class CampaignRepositoryTest {

    // spectra-scenario: order-campaign-assignment / Cascade rename
    /** 驗證改名與刪除開團時，訂單上寫法不同的開團名稱也會一起更新或移除 */
    @Test
    fun renameCampaign與removeCampaign_訂單的開團名稱是另一種寫法_也會更新() = runTest {
        // Given：「が」的兩種寫法
        val ledger = makeMemoryLedger()
        val repository = makeCampaignRepository(ledger.handle)
        val order = makeOrder("A0001").copy(campaignNames = listOf("other", "\u304B\u3099"))
        ledger.handle.write { database -> OrderRecords(database).insert(order) }.valueOrFail()

        val campaign = makeCampaign("C1", name = "\u304C")
        repository.saveCampaign(campaign, base = null).valueOrFail()

        // When
        val renamedCampaign = campaign.copy(name = "\u3050")
        repository.renameCampaign(renamedCampaign, base = campaign).valueOrFail()
        val renamed = ledger.fetchCampaignNames()
        // 開團改存另一種寫法，訂單上的名稱不變，刪除時仍要比對得到
        repository.saveCampaign(campaign.copy(name = "\u304F\u3099"), base = renamedCampaign).valueOrFail()
        repository.removeCampaign("C1").valueOrFail()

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
        val campaign = makeCampaign("C1", name = "\u304C")
        repository.saveCampaign(campaign, base = null).valueOrFail()

        // When
        repository.renameCampaign(campaign.copy(name = "\u304B\u3099"), base = campaign).valueOrFail()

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
        repository.saveCampaign(makeCampaign("C1"), base = null).valueOrFail()
        ledger.handle.write { links.forEach(CampaignRecords(it)::insert) }.valueOrFail()

        // When
        repository.saveReminderLink(makeLink("E3")).valueOrFail()
        val storedLinks = ledger.handle.read { CampaignRecords(it).fetchReminderLinks() }.valueOrFail()
        val currentLinks = repository.fetchReminderLinks().valueOrFail()
        val removedEvent = repository.removeCampaign("C1").valueOrFail()

        // Then
        assertEquals(listOf(makeLink("E3"), makeLink("E2")), storedLinks)
        assertEquals(mapOf("C1" to makeLink("E2")), currentLinks)
        assertEquals("E3", removedEvent)
        assertEquals(emptyMap(), repository.fetchReminderLinks().valueOrFail())
    }

    /** 驗證讀取一個開團目前的提醒時，有多筆取最後寫入的，沒有提醒時是 `null` */
    @Test
    fun fetchCurrentReminderLink_有兩筆與沒有提醒_取最後寫入的或沒有內容() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val repository = makeCampaignRepository(ledger.handle)
        val links = listOf("E1", "E2").map(::makeLink)
        ledger.handle.write { links.forEach(CampaignRecords(it)::insert) }.valueOrFail()

        // When
        val current = repository.fetchCurrentReminderLink("C1").valueOrFail()
        val missing = repository.fetchCurrentReminderLink("C2").valueOrFail()

        // Then
        assertEquals(makeLink("E2"), current)
        assertNull(missing)
    }

    // spectra-scenario: campaign-write-ordering / Local deletion is all or nothing
    /** 驗證刪除開團的最後一步失敗時，開團、訂單的歸屬與提醒都不變，也不通知其他畫面重新讀取 */
    @Test
    fun removeCampaign_刪除提醒失敗_開團與訂單都不變() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val repository = makeCampaignRepository(ledger.handle)
        val campaign = makeCampaign("C1", name = "四月團")
        val order = makeOrder("A0001").copy(campaignNames = listOf("四月團", "其他團"))
        repository.saveCampaign(campaign, base = null).valueOrFail()
        repository.saveReminderLink(makeLink("E1")).valueOrFail()
        ledger.handle.write { database -> OrderRecords(database).insert(order) }.valueOrFail()
        ledger.reject("DELETE ON CampaignReminder")
        val initialSequence = ledger.handle.changes.sequence.value

        // When
        repository.removeCampaign("C1").failureOrFail()

        // Then
        assertEquals(listOf(campaign), repository.fetchCampaigns().valueOrFail())
        assertEquals(listOf("四月團", "其他團"), ledger.fetchCampaignNames())
        assertEquals(mapOf("C1" to makeLink("E1")), repository.fetchReminderLinks().valueOrFail())
        assertEquals(initialSequence, ledger.handle.changes.sequence.value)
    }

    // spectra-scenario: order-campaign-assignment / A failed rename keeps the campaign and its orders on the old name / rename with a failing save
    // spectra-scenario: order-campaign-assignment / A failed rename keeps the campaign and its orders on the old name
    /** 驗證改寫訂單上的名稱失敗時，開團與訂單都留在舊名稱，也不通知其他畫面重新讀取 */
    @Test
    fun renameCampaign_改寫訂單失敗_開團與訂單都是舊名稱() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val repository = makeCampaignRepository(ledger.handle)
        val campaign = makeCampaign("C1", name = "四月團")
        val order = makeOrder("A0001").copy(campaignNames = listOf("四月團"))
        repository.saveCampaign(campaign, base = null).valueOrFail()
        ledger.handle.write { database -> OrderRecords(database).insert(order) }.valueOrFail()
        ledger.reject("INSERT ON OrderCampaign")
        val initialSequence = ledger.handle.changes.sequence.value

        // When
        repository.renameCampaign(campaign.copy(name = "五月團"), base = campaign).failureOrFail()

        // Then
        assertEquals(listOf(campaign), repository.fetchCampaigns().valueOrFail())
        assertEquals(listOf("四月團"), ledger.fetchCampaignNames())
        assertEquals(initialSequence, ledger.handle.changes.sequence.value)
    }

    /**
     * 讓之後的指定寫入失敗
     *
     * @param operation 要拒絕的寫入，寫法和 SQLite 的 trigger 相同，例如 `DELETE ON CampaignReminder`
     */
    private fun MemoryLedger.reject(operation: String) {
        execute("CREATE TRIGGER RejectWrite BEFORE $operation BEGIN SELECT RAISE(ABORT, 'rejected'); END")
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
