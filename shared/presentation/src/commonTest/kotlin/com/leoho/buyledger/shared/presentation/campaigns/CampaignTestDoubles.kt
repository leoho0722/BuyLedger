@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.capabilities.CalendarAccess
import com.leoho.buyledger.shared.capabilities.CalendarReminder
import com.leoho.buyledger.shared.capabilities.CalendarReminderCreation
import com.leoho.buyledger.shared.capabilities.CalendarReminderScheduler
import com.leoho.buyledger.shared.capabilities.SystemSettingsOpener
import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.data.CampaignEdits
import com.leoho.buyledger.shared.data.CampaignRemoval
import com.leoho.buyledger.shared.data.CampaignSaveOutcome
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.ReminderLinkSaveOutcome
import com.leoho.buyledger.shared.presentation.StoreRuntime
import com.leoho.buyledger.shared.presentation.makeTestRuntime
import com.leoho.buyledger.shared.presentation.statistics.AdjustableCalendarSource
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.TestScope

/**
 * 由測試決定結果的開團寫入，依呼叫順序記下函式與參數
 *
 * 只模擬刪除開團與提醒的寫入結果，新增、更新與改名不改變讀到的內容
 *
 * @property campaigns 讀到的開團
 */
internal class MockCampaignEdits(var campaigns: List<Campaign> = emptyList()) : CampaignEdits {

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

    /** 刪除的結果；`null` 時成功，內容是 [campaigns] 裡的名稱與 [reminderLinks] 裡的識別碼 */
    var removeResult: PersistenceResult<CampaignRemoval?>? = null

    /** 保存與清除提醒的結果 */
    var linkResult: PersistenceResult<Unit> = PersistenceResult.Success(Unit)

    /** 保存提醒時開團是否已經被別處刪除 */
    var isCampaignMissing = false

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
     * @return [removeResult]，沒有指定時是目前的名稱與提醒的事件識別碼，沒有這筆開團時是 `null`
     */
    override suspend fun removeCampaign(campaignId: String): PersistenceResult<CampaignRemoval?> {
        record("removeCampaign", campaignId)
        val removal = campaigns
            .firstOrNull { it.id == campaignId }
            ?.let { CampaignRemoval(it.name, reminderLinks[campaignId]?.eventIdentifier) }
        val result = removeResult ?: PersistenceResult.Success(removal)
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
     * @return [linkResult] 的失敗；成功時依 [isCampaignMissing] 決定是否保存
     */
    override suspend fun saveReminderLink(link: CampaignReminderLink): PersistenceResult<ReminderLinkSaveOutcome> {
        record("saveReminderLink", link)
        (linkResult as? PersistenceResult.Failure)?.let { return PersistenceResult.Failure(it.failure) }
        if (isCampaignMissing) return PersistenceResult.Success(ReminderLinkSaveOutcome.CampaignMissing)
        reminderLinks[link.campaignId] = link
        return PersistenceResult.Success(ReminderLinkSaveOutcome.Saved)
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
 * @property calls 記下呼叫的清單，傳入 [MockCampaignEdits.calls] 可以比對和資料寫入的先後
 */
internal class MockCalendarReminderScheduler(private val calls: MutableList<List<Any?>> = mutableListOf()) :
    CalendarReminderScheduler {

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

    /** 每次要求移除時指定的開團，順序和 [removed] 相同 */
    val removedCampaignIds = mutableListOf<String>()

    /**
     * 目前的權限
     *
     * @return 還沒詢問過時是 [CalendarAccess.NOT_DETERMINED]，否則是 [accessResult]
     */
    override fun access(): CalendarAccess = if (isAccessUndetermined) CalendarAccess.NOT_DETERMINED else accessResult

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
     * @param campaignId 事件所屬開團的識別碼
     * @param eventIdentifier 事件識別碼
     * @return [isRemovalSuccessful]
     */
    override suspend fun removeReminder(campaignId: String, eventIdentifier: String): Boolean {
        removed.add(eventIdentifier)
        removedCampaignIds.add(campaignId)
        calls.add(listOf("removeReminder", eventIdentifier))
        return isRemovalSuccessful
    }
}

/** 測試裡清單、詳情與表單所屬的視窗 */
internal const val TEST_WINDOW = "window-1"

/**
 * 建立處理行事曆提醒的物件
 *
 * @param edits 開團與提醒的讀寫
 * @param scheduler 系統行事曆
 * @param runtime 執行提醒寫入的環境
 * @return 使用台北曆法設定的新物件
 */
internal fun TestScope.makeReminderQueue(
    edits: CampaignEdits,
    scheduler: CalendarReminderScheduler,
    runtime: StoreRuntime = makeTestRuntime(),
): CampaignReminderQueue = CampaignReminderQueue(
    runtime = runtime,
    edits = edits,
    scheduler = scheduler,
    calendarSource = AdjustableCalendarSource(),
)

/**
 * 代替開團清單收取提醒的結果，直到測試結束；成功的提示不列入
 *
 * @param queue 要收取的來源
 * @return 收到的失敗，之後收到的也會加進來
 */
internal fun TestScope.collectNotices(queue: CampaignReminderQueue): List<CampaignNotice> {
    val notices = mutableListOf<CampaignNotice>()
    backgroundScope.launch {
        queue.receiveResults(TEST_WINDOW) { result ->
            if (result is CampaignReminderResult.NeedsNotice) notices.add(result.notice)
        }
    }
    testScheduler.runCurrent()
    return notices
}

/** 只記下開啟次數的系統設定 */
internal class MockSystemSettingsOpener : SystemSettingsOpener {

    /** 開啟的次數 */
    var openCount = 0
        private set

    /** 記下一次開啟 */
    override fun open() {
        openCount += 1
    }
}
