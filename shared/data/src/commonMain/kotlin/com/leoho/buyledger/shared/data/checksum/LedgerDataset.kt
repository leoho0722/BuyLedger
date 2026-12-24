package com.leoho.buyledger.shared.data.checksum

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.data.records.CampaignRecords
import com.leoho.buyledger.shared.data.records.LookupRecords
import com.leoho.buyledger.shared.data.records.OrderRecords
import com.leoho.buyledger.shared.data.schema.LedgerDatabase

/**
 * 帳本的全部紀錄；各清單的順序不影響 checksum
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

/**
 * 讀取資料庫的全部紀錄
 *
 * @return 帳本的全部紀錄，訂單帶有照片的雜湊與大小
 * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 有讀不懂的欄位時
 */
internal fun LedgerDatabase.readDataset(): LedgerDataset {
    val lookups = LookupRecords(this)
    val campaigns = CampaignRecords(this)
    val orders = OrderRecords(this)
    val photos = orders.fetchAllPhotos()
    return LedgerDataset(
        categories = lookups.fetchCategories(),
        paymentMethods = lookups.fetchPaymentMethods(),
        orderSources = lookups.fetchOrderSources(),
        reconciliationStatuses = lookups.fetchReconciliationStatuses(),
        feeItems = lookups.fetchFeeItems(),
        campaigns = campaigns.fetchAll(),
        reminderLinks = campaigns.fetchReminderLinks(),
        orders = orders.fetchAll().map { it.copy(photos = photos[it.id].orEmpty()) },
    )
}
