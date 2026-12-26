package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.capabilities.CalendarAccess
import com.leoho.buyledger.shared.capabilities.CalendarReminder
import com.leoho.buyledger.shared.capabilities.CalendarReminderCreation
import com.leoho.buyledger.shared.capabilities.CalendarReminderScheduler
import com.leoho.buyledger.shared.capabilities.SystemSettingsOpener
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.data.CampaignEdits
import com.leoho.buyledger.shared.data.CampaignSaveOutcome
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult

/**
 * 由測試決定結果的開團寫入，依呼叫順序記下函式與參數
 *
 * 只模擬刪除開團與提醒的寫入結果，新增、更新與改名不改變讀到的內容
 *
 * @property campaigns 讀到的開團
 */
internal class FakeCampaignEdits(var campaigns: List<Campaign> = emptyList()) : CampaignEdits {

    /** 依順序記下的呼叫，每一筆是函式名稱與參數；行事曆替身也記在這裡，可以比對先後 */
    val calls = mutableListOf<List<Any?>>()

    /** 每次寫入返回之前執行，測試用它讓操作停在途中；讀取不執行 */
    var beforeReturn: suspend () -> Unit = {}

    /** 目前保存的提醒，以開團識別碼對應 */
    val reminderLinks = mutableMapOf<String, CampaignReminderLink>()

    /** 讀取開團的結果；`null` 時成功讀到 [campaigns] */
    var readResult: PersistenceResult<List<Campaign>>? = null

    /** 新增、更新與改名的結果 */
    var saveResult: PersistenceResult<CampaignSaveOutcome> = PersistenceResult.Success(CampaignSaveOutcome.Saved)

    /** 刪除的結果，成功時的值是要移除的事件識別碼；`null` 時成功回傳 [reminderLinks] 裡的識別碼 */
    var removeResult: PersistenceResult<String?>? = null

    /** 保存與清除提醒的結果 */
    var linkResult: PersistenceResult<Unit> = PersistenceResult.Success(Unit)

    /** 讀取提醒失敗的原因；`null` 時成功讀到 [reminderLinks] 裡的提醒 */
    var linkReadFailure: PersistenceFailure? = null

    /** 讀取以外的呼叫 */
    val writes: List<List<Any?>>
        get() = calls.filterNot { (it.first() as String).startsWith("fetch") }

    /**
     * 測試指定的結果
     *
     * @return [readResult]，沒有指定時是 [campaigns]
     */
    override suspend fun fetchCurrentCampaigns(): PersistenceResult<List<Campaign>> {
        calls.add(listOf("fetchCurrentCampaigns"))
        return readResult ?: PersistenceResult.Success(campaigns)
    }

    /**
     * 測試指定的結果
     *
     * @param campaignId 開團編號
     * @return [linkReadFailure]，沒有指定時是 [reminderLinks] 裡的提醒
     */
    override suspend fun fetchCurrentReminderLink(campaignId: String): PersistenceResult<CampaignReminderLink?> {
        calls.add(listOf("fetchCurrentReminderLink", campaignId))
        val failure = linkReadFailure ?: return PersistenceResult.Success(reminderLinks[campaignId])
        return PersistenceResult.Failure(failure)
    }

    /**
     * 測試指定的結果
     *
     * @param campaign 要儲存的開團
     * @param base 編輯前的開團
     * @return [saveResult]
     */
    override suspend fun saveCampaign(campaign: Campaign, base: Campaign?): PersistenceResult<CampaignSaveOutcome> {
        record("saveCampaign", campaign, base)
        return saveResult
    }

    /**
     * 測試指定的結果
     *
     * @param campaign 改名後的開團
     * @param base 改名前的開團
     * @return [saveResult]
     */
    override suspend fun renameCampaign(campaign: Campaign, base: Campaign): PersistenceResult<CampaignSaveOutcome> {
        record("renameCampaign", campaign, base)
        return saveResult
    }

    /**
     * 測試指定的結果
     *
     * @param campaignId 開團編號
     * @return [removeResult]，沒有指定時是保存的提醒的事件識別碼
     */
    override suspend fun removeCampaign(campaignId: String): PersistenceResult<String?> {
        record("removeCampaign", campaignId)
        val result = removeResult ?: PersistenceResult.Success(reminderLinks[campaignId]?.eventIdentifier)
        if (result is PersistenceResult.Success) {
            campaigns = campaigns.filterNot { it.id == campaignId }
            reminderLinks.remove(campaignId)
        }
        return result
    }

    /**
     * 測試指定的結果
     *
     * @param link 提醒
     * @return [linkResult]
     */
    override suspend fun saveReminderLink(link: CampaignReminderLink): PersistenceResult<Unit> {
        record("saveReminderLink", link)
        if (linkResult is PersistenceResult.Success) reminderLinks[link.campaignId] = link
        return linkResult
    }

    /**
     * 測試指定的結果
     *
     * @param campaignId 開團編號
     * @return [linkResult]
     */
    override suspend fun removeReminderLink(campaignId: String): PersistenceResult<Unit> {
        record("removeReminderLink", campaignId)
        if (linkResult is PersistenceResult.Success) reminderLinks.remove(campaignId)
        return linkResult
    }

    /**
     * 記下寫入並等 [beforeReturn]
     *
     * @param function 函式名稱
     * @param arguments 參數
     */
    private suspend fun record(function: String, vararg arguments: Any?) {
        calls.add(listOf(function, *arguments))
        beforeReturn()
    }
}

/**
 * 由測試決定權限與結果的行事曆
 *
 * @property calls 記下呼叫的清單，傳入 [FakeCampaignEdits.calls] 可以比對和資料寫入的先後
 */
internal class FakeCalendarReminderScheduler(
    private val calls: MutableList<List<Any?>> = mutableListOf(),
) : CalendarReminderScheduler {

    /** 詢問權限後的結果 */
    var accessResult = CalendarAccess.GRANTED

    /** 是否還沒有詢問過使用者；詢問完成後變成 `false` */
    var isAccessUndetermined = false

    /** 詢問權限返回之前執行，測試用它讓系統對話框停著 */
    var beforeAccess: suspend () -> Unit = {}

    /** 建立事件的結果 */
    var creation: CalendarReminderCreation = CalendarReminderCreation.Created("event-new")

    /** 移除事件是否成功 */
    var isRemovalSuccessful = true

    /** 詢問權限的次數 */
    var accessRequestCount = 0
        private set

    /** 建立過的提醒 */
    val added = mutableListOf<CalendarReminder>()

    /** 要求移除的事件識別碼 */
    val removed = mutableListOf<String>()

    /**
     * 目前的權限
     *
     * @return 還沒詢問過時是 [CalendarAccess.NOT_DETERMINED]，否則是 [accessResult]
     */
    override fun access(): CalendarAccess =
        if (isAccessUndetermined) CalendarAccess.NOT_DETERMINED else accessResult

    /**
     * 記下詢問次數
     *
     * @return [accessResult]
     */
    override suspend fun requestAccess(): CalendarAccess {
        accessRequestCount += 1
        beforeAccess()
        isAccessUndetermined = false
        return accessResult
    }

    /**
     * 記下要建立的提醒
     *
     * @param reminder 提醒
     * @return [creation]
     */
    override suspend fun addReminder(reminder: CalendarReminder): CalendarReminderCreation {
        added.add(reminder)
        calls.add(listOf("addReminder", reminder))
        return creation
    }

    /**
     * 記下要移除的事件
     *
     * @param eventIdentifier 事件識別碼
     * @return [isRemovalSuccessful]
     */
    override suspend fun removeReminder(eventIdentifier: String): Boolean {
        removed.add(eventIdentifier)
        calls.add(listOf("removeReminder", eventIdentifier))
        return isRemovalSuccessful
    }
}

/** 只記下開啟次數的系統設定 */
internal class FakeSystemSettingsOpener : SystemSettingsOpener {

    /** 開啟的次數 */
    var openCount = 0
        private set

    /** 記下一次開啟 */
    override fun open() {
        openCount += 1
    }
}
