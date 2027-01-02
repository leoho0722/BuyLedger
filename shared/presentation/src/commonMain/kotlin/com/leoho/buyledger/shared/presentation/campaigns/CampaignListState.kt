package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.capabilities.LedgerCalendarSettings
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.presentation.ResidentTabActivity
import kotlin.time.Instant

/**
 * 開團清單的狀態
 *
 * @property content 畫面要顯示的內容
 * @property statusFilter 只顯示這個狀態的開團；`null` 時全部顯示
 * @property grouping 分組的單位
 * @property deletionCandidate 等待使用者確認刪除的開團；沒有時為 `null`
 * @property notice 要告知使用者的事；沒有時為 `null`
 * @property reminderFeedback 還沒顯示完的提醒成功提示；沒有時為 `null`。和 [notice] 互不取代，平台等說明關閉後再顯示
 * @property inputs 計算使用的內容與進行中的寫入，只給 reducer 使用
 */
@ConsistentCopyVisibility
public data class CampaignListState internal constructor(
    val content: CampaignListContent,
    val statusFilter: CampaignStatus?,
    val grouping: CampaignGrouping,
    val deletionCandidate: CampaignDeletionCandidate?,
    val notice: CampaignNotice?,
    val reminderFeedback: CampaignReminderFeedback?,
    internal val inputs: CampaignListInputs,
) {

    /**
     * 建立只有畫面內容的狀態，供平台的預覽與測試使用
     *
     * @param content 畫面要顯示的內容
     * @param statusFilter 狀態篩選
     * @param grouping 分組的單位
     * @param deletionCandidate 等待確認刪除的開團
     * @param notice 要告知使用者的事
     * @param reminderFeedback 提醒的成功提示
     */
    public constructor(
        content: CampaignListContent,
        statusFilter: CampaignStatus?,
        grouping: CampaignGrouping,
        deletionCandidate: CampaignDeletionCandidate?,
        notice: CampaignNotice?,
        reminderFeedback: CampaignReminderFeedback?,
    ) : this(
        content,
        statusFilter,
        grouping,
        deletionCandidate,
        notice,
        reminderFeedback,
        CampaignListInputs(),
    )
}

/** 開團清單顯示的內容 */
public sealed interface CampaignListContent {

    /** 第一次讀取或重試中，還沒有內容 */
    public data object Loading : CampaignListContent

    /** 還沒有任何內容可以顯示就失敗了 */
    public data object Failed : CampaignListContent

    /**
     * 讀到的開團
     *
     * @property referenceEpochMillis 區段標題依據的時間 (Unix 毫秒)，平台依它顯示今天與昨天；
     * 只在畫面出現、重試、回到畫面補算、回到前景與裝置時間大幅改變時更新
     * @property timeZoneId 計算採用的時區識別碼，標題要用同一個時區
     * @property hasCampaigns 是否有任何開團；沒有時顯示空畫面，有但區段是空的代表篩選後沒有符合的
     * @property isOrderReadFailed 最近一次是否沒有取得可用的訂單，平台要說明原因並提供重試；彙總是上一次讀到的，
     * 沒有讀到過時每一列都沒有彙總
     * @property sections 由新到舊的區段
     */
    public data class Loaded(
        val referenceEpochMillis: Long,
        val timeZoneId: String,
        val hasCampaigns: Boolean,
        val isOrderReadFailed: Boolean,
        val sections: List<CampaignSection>,
    ) : CampaignListContent
}

/**
 * 等待確認刪除的開團
 *
 * @property campaignId 開團的識別碼
 * @property name 開團名稱，確認訊息使用
 */
public data class CampaignDeletionCandidate(val campaignId: String, val name: String)

/**
 * 清單計算與寫入需要的內容
 *
 * @property ledger 最近一次讀到的開團與訂單；開團還沒有讀取成功過時為 `null`
 * @property calendarSettings 最近一次計算採用的曆法設定；還沒計算過時為 `null`
 * @property referenceTime 區段標題依據的時間；`null` 時下一次計算讀取現在時間
 * @property deletingIds 正在刪除的開團
 * @property tab 所在的分頁是否在畫面上，以及離開期間是否略過了計算
 * @property reminderFeedbackCampaignId 成功提示屬於哪一個開團，它被刪除或提醒有更新的結果時要收回；還沒有提示過時為 `null`
 * @property reminderFeedbackCount 收到過幾次提醒成功，決定下一次提示的序號
 */
internal data class CampaignListInputs(
    val ledger: CampaignLedger? = null,
    val calendarSettings: LedgerCalendarSettings? = null,
    val referenceTime: Instant? = null,
    val deletingIds: Set<String> = emptySet(),
    val tab: ResidentTabActivity = ResidentTabActivity(),
    val reminderFeedbackCampaignId: String? = null,
    val reminderFeedbackCount: Int = 0,
)
