@file:OptIn(LedgerLifecycleApi::class)

package com.leoho.buyledger.shared.data

import kotlin.test.AfterTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.time.Clock
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.runBlocking
import kotlinx.coroutines.test.runTest

/** [CampaignLedger] 讀取開團與提醒的測試 */
class CampaignLedgerTest {

    /** 測試用的暫存帳本，資料庫與照片都在暫存目錄裡 */
    private val temporary = TemporaryLedger()

    /** 測試用的共用資料庫連線 */
    private val handle = DatabaseHandle(fileDriverFactory(), Clock.System, Dispatchers.Default)

    /** 寫入測試資料的 repository */
    private val repository = makeCampaignRepository(handle)

    /** 被測試的開團讀取 */
    private val campaigns = makeCampaignLedger(repository)

    /** 關閉資料庫並刪除暫存目錄 */
    @AfterTest
    fun deleteFiles() = runBlocking {
        handle.close()
        temporary.delete()
    }

    /** 驗證開團讀出的每個欄位都和寫入的相同，沒有的日期是 `null` */
    @Test
    fun fetchCampaigns_日期有值與沒有值_讀出寫入的內容() = runTest {
        // Given
        handle.create(temporary.location)
        val settled = rawCampaign("C1", "settled")
        val ongoing = rawCampaign("C2", "ongoing")
            .copy(closeDateEpochMillis = null, status = "ongoing", settledDateEpochMillis = null)
        listOf(settled, ongoing).forEach {
            repository.saveCampaign(it.toCampaign().valueOrFail(), base = null).valueOrFail()
        }

        // When
        val result = campaigns.fetchCampaigns()

        // Then
        assertEquals(CampaignsReadResult.Loaded(listOf(settled, ongoing)), result)
    }

    /** 驗證提醒依開團編號的碼位排序，不依寫入的順序，也不依 UTF-16 碼元排序 */
    @Test
    fun fetchReminderLinks_寫入順序和編號順序不同_依編號的碼位排序() = runTest {
        // Given：U+10000 的 UTF-16 碼元排在 U+FF21 之前，碼位排在它之後
        handle.create(temporary.location)
        val identifiers = listOf("C2", "\uD800\uDC00", "\uFF21", "C10")
        identifiers.forEachIndexed { index, id ->
            repository.saveCampaign(rawCampaign(id, id).toCampaign().valueOrFail(), base = null).valueOrFail()
            val link = RawReminderLink(id, "E$index", index.toLong()).toCampaignReminderLink()
            repository.saveReminderLink(link).valueOrFail()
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

    /** 驗證資料庫關閉後，讀取開團與提醒都回報資料庫無法使用 */
    @Test
    fun fetchCampaigns與fetchReminderLinks_資料庫已關閉_都回報資料庫無法使用() = runTest {
        // Given
        handle.create(temporary.location)
        handle.close()

        // When
        val results = listOf(campaigns.fetchCampaigns(), campaigns.fetchReminderLinks())

        // Then
        val failure = LedgerFailure(LedgerFailureKind.DATABASE_UNAVAILABLE, "", "", "", "databaseUnavailable")
        assertEquals(listOf(CampaignsReadResult.Failed(failure), ReminderLinksReadResult.Failed(failure)), results)
    }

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
}
