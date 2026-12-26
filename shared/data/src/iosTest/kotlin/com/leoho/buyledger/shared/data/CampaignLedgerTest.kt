@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data

import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertIs
import kotlin.time.Clock
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.test.runTest

/** [CampaignLedger] 開團與提醒的讀寫測試 */
class CampaignLedgerTest {

    /** 測試用的暫存帳本，資料庫與照片都在暫存目錄裡 */
    private val temporary = TemporaryLedger()

    /** 測試用的共用資料庫連線 */
    private val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)

    /** 被測試的開團帳本 */
    private val campaigns = makeCampaignLedger(makeCampaignRepository(handle))

    /** 訂單帳本，用來確認開團名稱有沒有同步到訂單 */
    private val orders = makeOrderLedger(makeOrderRepository(handle), temporary.location)

    /** 關閉資料庫並刪除暫存目錄 */
    @AfterTest
    fun deleteFiles() = runBlocking {
        handle.close()
        temporary.delete()
    }

    /** 驗證開團新增與更新後，每次讀回的都是剛送出的內容 */
    @Test
    fun saveCampaign_新增後再更新_讀回送出的內容() = runTest {
        // Given
        handle.create(temporary.location)
        val original = rawCampaign("C1", "campaign")
        val updated = original.copy(
            closeDateEpochMillis = null,
            status = "ongoing",
            settledDateEpochMillis = null,
            notes = "new",
        )

        // When
        val added = campaigns.saveCampaign(original, base = null)
        val loadedAfterAdding = campaigns.fetchCampaigns()
        val saved = campaigns.saveCampaign(updated, base = original)

        // Then
        assertEquals(listOf(CampaignSaveResult.Saved, CampaignSaveResult.Saved), listOf(added, saved))
        assertEquals(CampaignsReadResult.Loaded(listOf(original)), loadedAfterAdding)
        assertEquals(CampaignsReadResult.Loaded(listOf(updated)), campaigns.fetchCampaigns())
    }

    /** 驗證訂單帶有這個開團的名稱時，改名會同時更新開團與訂單上的名稱 */
    @Test
    fun renameCampaign_訂單屬於這個開團_開團與訂單一起改名() = runTest {
        // Given
        handle.create(temporary.location)
        campaigns.saveCampaign(rawCampaign("C1", "old"), base = null)
        orders.createOrder(StagedOrder(rawOrder("A1", listOf("old", "other")), emptyList()))

        // When
        val result = campaigns.renameCampaign(rawCampaign("C1", "new"), base = rawCampaign("C1", "old"))

        // Then
        assertEquals(CampaignSaveResult.Saved, result)
        assertEquals(CampaignsReadResult.Loaded(listOf(rawCampaign("C1", "new"))), campaigns.fetchCampaigns())
        assertEquals(listOf("new", "other"), fetchCampaignNames())
    }

    /** 驗證刪除開團時，有提醒的回傳提醒的事件識別碼、沒有提醒的回傳 `null`，且訂單上的開團名稱也被移除 */
    @Test
    fun removeCampaign_有提醒與沒有提醒_回傳事件識別碼或null() = runTest {
        // Given
        handle.create(temporary.location)
        campaigns.saveCampaign(rawCampaign("C1", "first"), base = null)
        campaigns.saveCampaign(rawCampaign("C2", "second"), base = null)
        campaigns.saveReminderLink(RawReminderLink("C1", "E1", 1_700_000_000_000))
        orders.createOrder(StagedOrder(rawOrder("A1", listOf("first", "other")), emptyList()))

        // When
        val withReminder = campaigns.removeCampaign("C1")
        val withoutReminder = campaigns.removeCampaign("C2")

        // Then
        assertEquals(CampaignRemovalResult.Removed("E1"), withReminder)
        assertEquals(CampaignRemovalResult.Removed(null), withoutReminder)
        assertEquals(CampaignsReadResult.Loaded(emptyList()), campaigns.fetchCampaigns())
        assertEquals(ReminderLinksReadResult.Loaded(emptyList()), campaigns.fetchReminderLinks())
        assertEquals(listOf("other"), fetchCampaignNames())
    }

    /** 驗證提醒依開團編號的碼位排序，不依寫入的順序，也不依 UTF-16 碼元排序 */
    @Test
    fun fetchReminderLinks_寫入順序和編號順序不同_依編號的碼位排序() = runTest {
        // Given：U+10000 的 UTF-16 碼元排在 U+FF21 之前，碼位排在它之後
        handle.create(temporary.location)
        val identifiers = listOf("C2", "\uD800\uDC00", "\uFF21", "C10")
        identifiers.forEachIndexed { index, id ->
            campaigns.saveReminderLink(RawReminderLink(id, "E$index", index.toLong()))
        }

        // When
        val result = campaigns.fetchReminderLinks()

        // Then
        val expected = listOf(
            RawReminderLink("C10", "E3", 3),
            RawReminderLink("C2", "E0", 0),
            RawReminderLink("\uFF21", "E2", 2),
            RawReminderLink("\uD800\uDC00", "E1", 1),
        )
        assertEquals(ReminderLinksReadResult.Loaded(expected), result)
    }

    /** 驗證刪除開團的提醒時只移除提醒，開團本身保留 */
    @Test
    fun removeReminderLink_開團有提醒_只刪除提醒() = runTest {
        // Given
        handle.create(temporary.location)
        campaigns.saveCampaign(rawCampaign("C1", "campaign"), base = null)
        campaigns.saveReminderLink(RawReminderLink("C1", "E1", 1))

        // When
        val result = campaigns.removeReminderLink("C1")

        // Then
        assertEquals(LedgerWriteResult.Completed, result)
        assertEquals(ReminderLinksReadResult.Loaded(emptyList()), campaigns.fetchReminderLinks())
        assertEquals(CampaignsReadResult.Loaded(listOf(rawCampaign("C1", "campaign"))), campaigns.fetchCampaigns())
    }

    /** 驗證基底是過期或已刪除的內容、或新增的編號已存在時不寫入，並交出目前的開團 */
    @Test
    fun saveCampaign與renameCampaign_基底過期或開團已刪除_交出目前的內容且不寫入() = runTest {
        // Given
        handle.create(temporary.location)
        val original = rawCampaign("C1", "campaign")
        val current = original.copy(notes = "new")
        campaigns.saveCampaign(original, base = null)
        campaigns.saveCampaign(current, base = original)
        val edited = original.copy(name = "renamed")

        // When
        val outdated = listOf(
            campaigns.saveCampaign(edited, base = original),
            campaigns.renameCampaign(edited, base = original),
            campaigns.saveCampaign(edited, base = null),
        )
        val loaded = campaigns.fetchCampaigns()
        campaigns.removeCampaign("C1")
        val removed = listOf(
            campaigns.saveCampaign(edited, base = current),
            campaigns.renameCampaign(edited, base = current),
        )

        // Then
        assertEquals(List(3) { CampaignSaveResult.Conflict(current) }, outdated)
        assertEquals(CampaignsReadResult.Loaded(listOf(current)), loaded)
        assertEquals(List(2) { CampaignSaveResult.Conflict(current = null) }, removed)
        assertEquals(CampaignsReadResult.Loaded(emptyList()), campaigns.fetchCampaigns())
    }

    // spectra-scenario: shared-ledger-database / Saving an unchanged campaign from Swift during Phase 4
    /** 驗證 Swift 把三個日期都換算成少 1 毫秒時仍視為沒有改過，存回後日期和原本相同 */
    @Test
    fun saveCampaign與renameCampaign_日期差1毫秒_存回後內容不變() = runTest {
        // Given
        handle.create(temporary.location)
        val stored = rawCampaign("C1", "campaign")
        campaigns.saveCampaign(stored, base = null)
        val converted = stored.copy(
            openDateEpochMillis = 1_699_999_999_999,
            closeDateEpochMillis = 1_700_086_399_999,
            settledDateEpochMillis = 1_700_172_799_999,
        )

        // When
        val results = listOf(
            campaigns.saveCampaign(converted, base = converted),
            campaigns.renameCampaign(converted, base = converted),
        )

        // Then
        assertEquals(List(2) { CampaignSaveResult.Saved }, results)
        assertEquals(CampaignsReadResult.Loaded(listOf(stored)), campaigns.fetchCampaigns())
    }

    /** 驗證任一個日期相差 2 毫秒時儲存與改名都視為已經改過 */
    @Test
    fun saveCampaign與renameCampaign_日期差2毫秒_視為已經改過() = runTest {
        // Given
        handle.create(temporary.location)
        val stored = rawCampaign("C1", "campaign")
        campaigns.saveCampaign(stored, base = null)
        val bases = listOf(
            stored.copy(openDateEpochMillis = 1_699_999_999_998),
            stored.copy(closeDateEpochMillis = 1_700_086_399_998),
            stored.copy(settledDateEpochMillis = 1_700_172_799_998),
        )

        // When
        val results = bases.flatMap { base ->
            listOf(campaigns.saveCampaign(base, base = base), campaigns.renameCampaign(base, base = base))
        }

        // Then
        assertEquals(List(6) { CampaignSaveResult.Conflict(stored) }, results)
        assertEquals(CampaignsReadResult.Loaded(listOf(stored)), campaigns.fetchCampaigns())
    }

    /** 驗證開團或基底的狀態讀不懂時，儲存與改名都指出該欄位，且不寫入任何資料 */
    @Test
    fun saveCampaign與renameCampaign_狀態讀不懂_指出欄位且不寫入() = runTest {
        // Given
        handle.create(temporary.location)
        val valid = rawCampaign("C1", "campaign")
        val invalid = valid.copy(status = "unknown")

        // When
        val results = listOf(
            campaigns.saveCampaign(invalid, base = null),
            campaigns.saveCampaign(valid, base = invalid),
            campaigns.renameCampaign(invalid, base = valid),
            campaigns.renameCampaign(valid, base = invalid),
        )

        // Then
        val failure =
            LedgerFailure(LedgerFailureKind.DATA_CORRUPTION, "Campaign", "C1", "status", "dataCorruption")
        assertEquals(List(4) { CampaignSaveResult.Failed(failure) }, results)
        assertEquals(CampaignsReadResult.Loaded(emptyList()), campaigns.fetchCampaigns())
    }

    /** 驗證資料庫關閉後，讀取與寫入都回報資料庫無法使用 */
    @Test
    fun 讀取與寫入_資料庫已關閉_都回報資料庫無法使用() = runTest {
        // Given
        handle.create(temporary.location)
        handle.close()
        val campaign = rawCampaign("C1", "campaign")

        // When
        val results = listOf(
            campaigns.fetchCampaigns(),
            campaigns.saveCampaign(campaign, base = null),
            campaigns.removeCampaign("C1"),
            campaigns.renameCampaign(campaign, base = campaign),
            campaigns.fetchReminderLinks(),
            campaigns.saveReminderLink(RawReminderLink("C1", "E1", 1)),
            campaigns.removeReminderLink("C1"),
        )

        // Then
        val failure =
            LedgerFailure(LedgerFailureKind.DATABASE_UNAVAILABLE, "", "", "", "databaseUnavailable")
        val expected = listOf(
            CampaignsReadResult.Failed(failure),
            CampaignSaveResult.Failed(failure),
            CampaignRemovalResult.Failed(failure),
            CampaignSaveResult.Failed(failure),
            ReminderLinksReadResult.Failed(failure),
            LedgerWriteResult.Failed(failure),
            LedgerWriteResult.Failed(failure),
        )
        assertEquals(expected, results)
    }

    /**
     * 讀出資料庫裡唯一一筆訂單
     *
     * @return 該訂單上的開團名稱
     */
    private suspend fun fetchCampaignNames(): List<String> =
        assertIs<OrdersReadResult.Loaded>(orders.fetchOrders()).orders.single().campaignNames

    /**
     * 建立測試用的開團，狀態是 `closed`，日期使用固定的毫秒值
     *
     * @param id 開團編號
     * @param name 開團名稱
     * @return 開團的原始資料
     */
    private fun rawCampaign(id: String, name: String) = RawCampaign(
        id = id,
        name = name,
        openDateEpochMillis = 1_700_000_000_000,
        closeDateEpochMillis = 1_700_086_400_000,
        status = "closed",
        settledDateEpochMillis = 1_700_172_800_000,
        notes = "notes",
    )

    /**
     * 建立測試用的訂單，只有編號與開團名稱由參數決定，其餘欄位是固定的值
     *
     * @param id 訂單編號
     * @param campaignNames 訂單上的開團名稱
     * @return 訂單的原始資料
     */
    private fun rawOrder(id: String, campaignNames: List<String>) = RawOrder(
        id = id,
        customerName = "Customer",
        customerInitials = "C",
        customerTier = "new",
        status = "confirmed",
        currency = "TWD",
        dateEpochMillis = 1_700_000_000_000,
        items = emptyList(),
        itemCost = "0",
        domesticShipping = "0",
        internationalShipping = "0",
        foreignDomesticShipping = "0",
        chargedAmount = "100",
        cardlessDeductionAmount = "0",
        cardlessSupplementAmount = "0",
        orderSource = "",
        categories = emptyList(),
        paymentMethod = "",
        notes = "",
        reconciliationStatus = "",
        campaignNames = campaignNames,
        paymentReceiptStatus = "pending",
        mergedSourceIds = emptyList(),
        feeEntries = emptyList(),
    )
}
