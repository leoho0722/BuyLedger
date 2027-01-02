package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo

/**
 * 帳本的全部紀錄；照片檔不在裡面
 *
 * 不含幣別清單：它是可以重新下載的快取
 *
 * @property categories 商品類別名稱
 * @property paymentMethods 付款方式主檔
 * @property orderSources 訂單來源主檔
 * @property reconciliationStatuses 對帳狀態名稱
 * @property feeItems 費用項目主檔
 * @property campaigns 全部開團
 * @property reminderLinks 全部行事曆提醒
 * @property orders 全部訂單，包含照片
 */
public class LedgerDataset(
    public val categories: List<String>,
    public val paymentMethods: List<PaymentMethodInfo>,
    public val orderSources: List<OrderSourceInfo>,
    public val reconciliationStatuses: List<String>,
    public val feeItems: List<FeeItemInfo>,
    public val campaigns: List<Campaign>,
    public val reminderLinks: List<CampaignReminderLink>,
    public val orders: List<LedgerOrder>,
)
