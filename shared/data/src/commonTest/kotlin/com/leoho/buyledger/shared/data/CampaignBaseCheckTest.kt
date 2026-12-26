package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.data.records.CampaignRecords
import com.leoho.buyledger.shared.data.records.OrderRecords
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull
import kotlin.time.Duration.Companion.milliseconds
import kotlin.time.Instant
import kotlinx.coroutines.test.runTest

/** 測試 [CampaignRepository] 的寫入和呼叫端看到的內容不同時，不以過期的內容蓋掉開團 */
class CampaignBaseCheckTest {

    /** 每個欄位都有值的開團 */
    private val detailedCampaign = Campaign(
        id = "C1",
        name = "Spring",
        openDate = Instant.fromEpochMilliseconds(1_700_000_000_100),
        closeDate = Instant.fromEpochMilliseconds(1_700_100_000_100),
        status = CampaignStatus.ONGOING,
        settledDate = Instant.fromEpochMilliseconds(1_700_200_000_100),
        notes = "notes",
    )

    /** 驗證新增時沒有基底、更新與改名時基底和資料庫相同，三種寫入都成功 */
    @Test
    fun saveCampaign與renameCampaign_基底相同_寫入() = runTest {
        // Given
        val repository = makeCampaignRepository(makeMemoryLedger().handle)
        val edited = detailedCampaign.copy(notes = "edited")
        val renamed = edited.copy(name = "Summer")

        // When
        val outcomes = listOf(
            repository.saveCampaign(detailedCampaign, base = null).valueOrFail(),
            repository.saveCampaign(edited, base = detailedCampaign).valueOrFail(),
            repository.renameCampaign(renamed, base = edited).valueOrFail(),
        )

        // Then
        assertEquals(List(3) { CampaignSaveOutcome.Saved }, outcomes)
        assertEquals(listOf(renamed), repository.fetchCampaigns().valueOrFail())
    }

    /** 驗證基底的任一欄位和資料庫不同 (日期只差 1 毫秒) 時回報衝突，開團、訂單與變更序號都不變 */
    @Test
    fun saveCampaign與renameCampaign_基底有一個欄位不同_回報衝突且不寫入() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val repository = makeCampaignRepository(ledger.handle)
        repository.saveCampaign(detailedCampaign, base = null).valueOrFail()
        val order = makeOrder("A0001").copy(campaignNames = listOf("Spring"))
        ledger.handle.write { OrderRecords(it).insert(order) }.valueOrFail()
        val edited = detailedCampaign.copy(name = "Winter", notes = "edited")
        val initialSequence = ledger.handle.changes.sequence.value

        for ((field, base) in basesWithOneChange(detailedCampaign)) {
            // When
            val outcomes = listOf(
                repository.saveCampaign(edited, base).valueOrFail(),
                repository.renameCampaign(edited, base).valueOrFail(),
            )

            // Then
            assertEquals(List(2) { CampaignSaveOutcome.Conflict(detailedCampaign) }, outcomes, field)
        }
        assertEquals(listOf(detailedCampaign), repository.fetchCampaigns().valueOrFail())
        assertEquals(listOf(order), makeOrderRepository(ledger.handle).fetchOrders().valueOrFail())
        assertEquals(initialSequence, ledger.handle.changes.sequence.value)
    }

    /** 驗證 [basesWithOneChange] 涵蓋 [RawCampaign] 識別碼以外的每個欄位，新增欄位而沒有加進測試時會失敗 */
    @Test
    fun basesWithOneChange_和資料類別的欄位比較_沒有遺漏() {
        // When
        val testedFields = basesWithOneChange(detailedCampaign).map { it.first }

        // Then
        assertEquals((fieldNames(detailedCampaign.toRawCampaign()) - "id").toSet(), testedFields.toSet())
    }

    /** 驗證開團已刪除時回報沒有目前內容的衝突，也不會重新新增它 */
    @Test
    fun saveCampaign與renameCampaign_開團已刪除_回報衝突且不新增() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val repository = makeCampaignRepository(ledger.handle)
        repository.saveCampaign(detailedCampaign, base = null).valueOrFail()
        repository.removeCampaign("C1").valueOrFail()
        val initialSequence = ledger.handle.changes.sequence.value

        // When
        val outcomes = listOf(
            repository.saveCampaign(detailedCampaign, base = detailedCampaign).valueOrFail(),
            repository.renameCampaign(detailedCampaign.copy(name = "Summer"), base = detailedCampaign).valueOrFail(),
        )

        // Then
        assertEquals(List(2) { CampaignSaveOutcome.Conflict(current = null) }, outcomes)
        assertEquals(emptyList(), repository.fetchCampaigns().valueOrFail())
        assertEquals(initialSequence, ledger.handle.changes.sequence.value)
    }

    /** 驗證沒有基底的新增遇到已經使用的編號時回報衝突，原本的開團不變 */
    @Test
    fun saveCampaign_新增的編號已經存在_回報衝突且不寫入() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val repository = makeCampaignRepository(ledger.handle)
        repository.saveCampaign(detailedCampaign, base = null).valueOrFail()
        val initialSequence = ledger.handle.changes.sequence.value

        // When
        val outcome = repository.saveCampaign(makeCampaign("C1", name = "Summer"), base = null).valueOrFail()

        // Then
        assertEquals(CampaignSaveOutcome.Conflict(detailedCampaign), outcome)
        assertEquals(listOf(detailedCampaign), repository.fetchCampaigns().valueOrFail())
        assertEquals(initialSequence, ledger.handle.changes.sequence.value)
    }

    // spectra-scenario: shared-ledger-database / Saving a campaign that was closed automatically
    /** 驗證讀取後開團已經結單時，以先前的內容存檔回報衝突，保留結單狀態與備註 */
    @Test
    fun saveCampaign_讀取後開團已經結單_回報衝突並保留結單的開團() = runTest {
        // Given
        val repository = makeCampaignRepository(makeMemoryLedger().handle)
        repository.saveCampaign(detailedCampaign, base = null).valueOrFail()
        val closed = detailedCampaign.copy(status = CampaignStatus.CLOSED)
        repository.saveCampaign(closed, base = detailedCampaign).valueOrFail()

        // When
        val outcome = repository
            .saveCampaign(detailedCampaign.copy(notes = "new notes"), base = detailedCampaign)
            .valueOrFail()

        // Then
        assertEquals(CampaignSaveOutcome.Conflict(closed), outcome)
        assertEquals(listOf(closed), repository.fetchCampaigns().valueOrFail())
    }

    /** 驗證基底的名稱只是另一種 Unicode 寫法時視為沒有改過 */
    @Test
    fun saveCampaign_基底的名稱只是另一種寫法_寫入() = runTest {
        // Given：「が」的兩種寫法
        val repository = makeCampaignRepository(makeMemoryLedger().handle)
        val stored = makeCampaign("C1", name = "\u304C")
        repository.saveCampaign(stored, base = null).valueOrFail()

        // When
        val outcome = repository
            .saveCampaign(stored.copy(notes = "edited"), base = stored.copy(name = "\u304B\u3099"))
            .valueOrFail()

        // Then
        assertEquals(CampaignSaveOutcome.Saved, outcome)
        assertEquals(listOf(stored.copy(notes = "edited")), repository.fetchCampaigns().valueOrFail())
    }

    /** 驗證容許 1 毫秒時，每個日期都少 1 毫秒的內容仍可寫入，資料庫的日期不變 */
    @Test
    fun saveCampaign與renameCampaign_日期差一毫秒且容許一毫秒_寫入並保留資料庫的日期() = runTest {
        // Given
        val repository = makeCampaignRepository(makeMemoryLedger().handle)
        repository.saveCampaign(detailedCampaign, base = null).valueOrFail()
        val seen = detailedCampaign.copy(
            openDate = detailedCampaign.openDate - 1.milliseconds,
            closeDate = detailedCampaign.closeDate?.minus(1.milliseconds),
            settledDate = detailedCampaign.settledDate?.minus(1.milliseconds),
        )
        val edited = seen.copy(notes = "edited")

        // When
        val unchanged = repository.saveCampaign(seen, base = seen, dateTolerance = 1.milliseconds).valueOrFail()
        val afterUnchanged = repository.fetchCampaigns().valueOrFail()
        val saved = repository.saveCampaign(edited, base = seen, dateTolerance = 1.milliseconds).valueOrFail()
        val renamed = repository
            .renameCampaign(edited.copy(name = "Summer"), base = edited, dateTolerance = 1.milliseconds)
            .valueOrFail()

        // Then
        assertEquals(List(3) { CampaignSaveOutcome.Saved }, listOf(unchanged, saved, renamed))
        assertEquals(listOf(detailedCampaign), afterUnchanged)
        assertEquals(
            listOf(detailedCampaign.copy(name = "Summer", notes = "edited")),
            repository.fetchCampaigns().valueOrFail(),
        )
    }

    /** 驗證容許 1 毫秒時，任一個日期差 2 毫秒仍是衝突 */
    @Test
    fun saveCampaign與renameCampaign_日期差兩毫秒且容許一毫秒_回報衝突() = runTest {
        // Given
        val repository = makeCampaignRepository(makeMemoryLedger().handle)
        repository.saveCampaign(detailedCampaign, base = null).valueOrFail()
        val bases = listOf(
            "openDate" to detailedCampaign.copy(openDate = detailedCampaign.openDate - 2.milliseconds),
            "closeDate" to detailedCampaign.copy(closeDate = detailedCampaign.closeDate?.minus(2.milliseconds)),
            "settledDate" to detailedCampaign.copy(settledDate = detailedCampaign.settledDate?.minus(2.milliseconds)),
        )

        for ((field, base) in bases) {
            // When
            val outcomes = listOf(
                repository.saveCampaign(base, base, dateTolerance = 1.milliseconds).valueOrFail(),
                repository.renameCampaign(base, base, dateTolerance = 1.milliseconds).valueOrFail(),
            )

            // Then
            assertEquals(List(2) { CampaignSaveOutcome.Conflict(detailedCampaign) }, outcomes, field)
        }
        assertEquals(listOf(detailedCampaign), repository.fetchCampaigns().valueOrFail())
    }

    // spectra-scenario: shared-ledger-database / Removing a campaign that was renamed
    /** 驗證刪除改過名的開團時，以資料庫目前的名稱改寫訂單 */
    @Test
    fun removeCampaign_開團已經改名_移除訂單上目前的名稱() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val repository = makeCampaignRepository(ledger.handle)
        repository.saveCampaign(detailedCampaign, base = null).valueOrFail()
        val order = makeOrder("A0001").copy(campaignNames = listOf("Spring", "other"))
        ledger.handle.write { OrderRecords(it).insert(order) }.valueOrFail()
        repository.renameCampaign(detailedCampaign.copy(name = "Summer"), base = detailedCampaign).valueOrFail()

        // When
        repository.removeCampaign("C1").valueOrFail()

        // Then
        assertEquals(emptyList(), repository.fetchCampaigns().valueOrFail())
        assertEquals(
            listOf("other"),
            makeOrderRepository(ledger.handle).fetchOrders().valueOrFail().single().campaignNames,
        )
    }

    /** 驗證刪除不存在的開團時成功但不寫入任何資料 */
    @Test
    fun removeCampaign_開團不存在_不寫入() = runTest {
        // Given
        val ledger = makeMemoryLedger()
        val repository = makeCampaignRepository(ledger.handle)
        val order = makeOrder("A0001").copy(campaignNames = listOf("Spring"))
        val link = CampaignReminderLink("C1", "event", Instant.fromEpochMilliseconds(1_700_000_000_000))
        ledger.handle.write { database ->
            OrderRecords(database).insert(order)
            CampaignRecords(database).insert(link)
        }.valueOrFail()
        val initialSequence = ledger.handle.changes.sequence.value

        // When
        val eventIdentifier = repository.removeCampaign("C1").valueOrFail()

        // Then
        assertNull(eventIdentifier)
        assertEquals(listOf(order), makeOrderRepository(ledger.handle).fetchOrders().valueOrFail())
        assertEquals(mapOf("C1" to link), repository.fetchReminderLinks().valueOrFail())
        assertEquals(initialSequence, ledger.handle.changes.sequence.value)
    }

    /**
     * 各改一個欄位的基底
     *
     * @param campaign 原本的開團，結單日期與結團日期都有值
     * @return 改過的欄位名稱與基底
     */
    private fun basesWithOneChange(campaign: Campaign): List<Pair<String, Campaign>> = listOf(
        "name" to campaign.copy(name = "Autumn"),
        "openDateEpochMillis" to campaign.copy(openDate = campaign.openDate + 1.milliseconds),
        "closeDateEpochMillis" to campaign.copy(closeDate = campaign.closeDate?.plus(1.milliseconds)),
        "closeDateEpochMillis" to campaign.copy(closeDate = null),
        "status" to campaign.copy(status = CampaignStatus.CLOSED),
        "settledDateEpochMillis" to campaign.copy(settledDate = campaign.settledDate?.plus(1.milliseconds)),
        "settledDateEpochMillis" to campaign.copy(settledDate = null),
        "notes" to campaign.copy(notes = "other"),
    )
}
