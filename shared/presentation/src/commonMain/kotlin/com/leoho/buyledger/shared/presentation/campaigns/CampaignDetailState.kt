package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus

/**
 * 開團詳情的狀態
 *
 * @property content 畫面要顯示的內容
 * @property isShowingUnpaidOnly 分貨清單是否只顯示還沒全部收款的客戶
 * @property confirmation 等待使用者確認的操作；沒有時為 `null`
 * @property isWriting 是否正在寫入這個開團，期間不能再變更狀態、結團或刪除；不含訂單的收款狀態
 * @property notice 要告知使用者的事；沒有時為 `null`
 * @property inputs 計算使用的內容，只給 reducer 使用
 */
@ConsistentCopyVisibility
public data class CampaignDetailState internal constructor(
    val content: CampaignDetailContent,
    val isShowingUnpaidOnly: Boolean,
    val confirmation: CampaignDetailConfirmation?,
    val isWriting: Boolean,
    val notice: CampaignNotice?,
    internal val inputs: CampaignDetailInputs,
) {

    /**
     * 建立只有畫面內容的狀態，供平台的預覽與測試使用
     *
     * @param content 畫面要顯示的內容
     * @param isShowingUnpaidOnly 是否只顯示未收款
     * @param confirmation 等待確認的操作
     * @param isWriting 是否寫入中
     * @param notice 要告知使用者的事
     */
    public constructor(
        content: CampaignDetailContent,
        isShowingUnpaidOnly: Boolean,
        confirmation: CampaignDetailConfirmation?,
        isWriting: Boolean,
        notice: CampaignNotice?,
    ) : this(content, isShowingUnpaidOnly, confirmation, isWriting, notice, CampaignDetailInputs())
}

/** 開團詳情顯示的內容 */
public sealed interface CampaignDetailContent {

    /** 第一次讀取或重試中，還沒有內容 */
    public data object Loading : CampaignDetailContent

    /** 還沒有任何內容可以顯示就失敗了 */
    public data object Failed : CampaignDetailContent

    /**
     * 讀到的開團
     *
     * @property name 開團名稱
     * @property status 是否仍在收單
     * @property isSettled 是否已結團
     * @property openDateEpochMillis 開團日期 (Unix 毫秒)
     * @property closeDateEpochMillis 結單日期 (Unix 毫秒)；持續收單時為 `null`
     * @property settledDateEpochMillis 結團日期 (Unix 毫秒)；尚未結團時為 `null`
     * @property notes 備註；沒有時是空字串
     * @property reminderEpochMillis 訂購提醒的時間 (Unix 毫秒)；沒有提醒時為 `null`
     * @property isOrderReadFailed 最近一次是否沒有取得可用的訂單，平台要說明原因並提供重試
     * @property figures 由最近一次讀到的訂單算出的結算與分貨；沒有讀到過時為 `null`
     */
    public data class Loaded(
        val name: String,
        val status: CampaignStatus,
        val isSettled: Boolean,
        val openDateEpochMillis: Long,
        val closeDateEpochMillis: Long?,
        val settledDateEpochMillis: Long?,
        val notes: String,
        val reminderEpochMillis: Long?,
        val isOrderReadFailed: Boolean,
        val figures: CampaignDetailFigures?,
    ) : CampaignDetailContent
}

/**
 * 由訂單算出的內容
 *
 * @property settlement 全部歸屬訂單的結算，不受未收款篩選影響
 * @property distribution 依客戶名稱排序的分貨，只顯示未收款時不含已全部收款的客戶
 */
public data class CampaignDetailFigures(
    val settlement: CampaignSettlement,
    val distribution: List<CampaignDistributionItem>,
)

/**
 * 開團的結算；金額是正規化十進位字串，單位是新台幣
 *
 * @property receivables 應收金額
 * @property receivedAmount 已收金額
 * @property outstandingAmount 未收金額
 * @property receivedRatio 已收比例，只用於進度條
 * @property totalCost 總成本
 * @property profit 毛利
 * @property margin 毛利率，`0.5` 是 50%
 * @property arrivedCount 已到貨的訂單筆數
 * @property expectedArrivalCount 未取消也未合併的訂單筆數
 * @property arrivalRatio 到貨比例，只用於進度條
 */
public data class CampaignSettlement(
    val receivables: String,
    val receivedAmount: String,
    val outstandingAmount: String,
    val receivedRatio: Double,
    val totalCost: String,
    val profit: String,
    val margin: String,
    val arrivedCount: Int,
    val expectedArrivalCount: Int,
    val arrivalRatio: Double,
)

/**
 * 分貨清單的一位客戶
 *
 * @property customerName 客戶名稱
 * @property totalQuantity 商品件數
 * @property totalAmount 應收金額，正規化十進位字串
 * @property isFullyReceived 是否全部已收款
 * @property orders 這位客戶的訂單，日期由新到舊
 */
public data class CampaignDistributionItem(
    val customerName: String,
    val totalQuantity: Long,
    val totalAmount: String,
    val isFullyReceived: Boolean,
    val orders: List<CampaignOrderItem>,
)

/**
 * 分貨清單的一筆訂單
 *
 * @property orderId 訂單編號
 * @property displayId 畫面顯示的訂單編號
 * @property itemSummary 商品摘要；沒有商品時為 `null`
 * @property chargedAmount 收款金額，正規化十進位字串
 * @property receiptStatus 收款進度
 */
public data class CampaignOrderItem(
    val orderId: String,
    val displayId: String,
    val itemSummary: String?,
    val chargedAmount: String,
    val receiptStatus: PaymentReceiptStatus,
)

/** 詳情上要先詢問的操作 */
public enum class CampaignConfirmationKind {

    /** 結團 */
    SETTLEMENT,

    /** 刪除開團 */
    DELETION,
}

/**
 * 等待使用者確認的操作
 *
 * @property kind 操作
 * @property campaignName 開團名稱，確認訊息使用
 */
public data class CampaignDetailConfirmation(val kind: CampaignConfirmationKind, val campaignName: String)

/**
 * 詳情計算需要的內容
 *
 * @property ledger 最近一次讀到的開團與訂單；開團還沒有讀取成功過時為 `null`
 * @property reminderLinks 最近一次讀到的提醒，以開團識別碼對應
 * @property receiptWritingOrderIds 正在寫入收款狀態的訂單編號，期間同一筆不能再變更
 * @property isDeleting 是否正在刪除這個開團，期間不因開團消失要求關閉
 * @property isCloseRequested 是否已經要求過關閉
 */
internal data class CampaignDetailInputs(
    val ledger: CampaignLedger? = null,
    val reminderLinks: Map<String, CampaignReminderLink> = emptyMap(),
    val receiptWritingOrderIds: Set<String> = emptySet(),
    val isDeleting: Boolean = false,
    val isCloseRequested: Boolean = false,
)
