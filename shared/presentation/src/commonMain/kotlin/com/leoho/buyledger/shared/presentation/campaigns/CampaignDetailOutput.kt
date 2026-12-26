package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.presentation.Destination

/** 開團詳情交給父層處理的事 */
public sealed interface CampaignDetailOutput {

    /**
     * 開啟另一個畫面
     *
     * @property destination 要開啟的畫面
     */
    public data class Navigate(val destination: Destination) : CampaignDetailOutput

    /** 開團已經不存在，要關閉詳情 */
    public data object CloseRequested : CampaignDetailOutput

    /**
     * 開團已刪除，訂單上的名稱已一併移除；依名稱篩選訂單的畫面要跟著清掉
     *
     * @property name 刪除的開團名稱
     */
    public data class CampaignDeleted(val name: String) : CampaignDetailOutput

    /**
     * 有提醒的事要交給開團清單
     *
     * @property request 提醒要求
     */
    public data class ReminderRequested(val request: CampaignReminderRequest) : CampaignDetailOutput

    /**
     * 使用者切換只看未收款，父層保存後建立下一個詳情時帶入
     *
     * @property isShowingUnpaidOnly 是否只顯示未收款
     */
    public data class UnpaidOnlyChanged(val isShowingUnpaidOnly: Boolean) : CampaignDetailOutput

    /**
     * 要把一筆訂單改成另一個收款狀態，由訂單端寫入
     *
     * @property orderId 訂單編號
     * @property status 要改成的狀態
     */
    public data class ReceiptStatusToggleRequested(
        val orderId: String,
        val status: PaymentReceiptStatus,
    ) : CampaignDetailOutput
}
