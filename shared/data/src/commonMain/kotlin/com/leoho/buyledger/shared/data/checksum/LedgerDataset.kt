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
 * 帳本的全部紀錄，用來判斷兩個資料庫的內容是否相同；各清單的順序不影響結果
 *
 * 不含幣別名稱：它是可以重新下載的快取
 *
 * @property orders 全部訂單，包含照片
 */
internal class LedgerDataset(
    val categories: List<String>,
    val paymentMethods: List<PaymentMethodInfo>,
    val orderSources: List<OrderSourceInfo>,
    val reconciliationStatuses: List<String>,
    val feeItems: List<FeeItemInfo>,
    val campaigns: List<Campaign>,
    val reminderLinks: List<CampaignReminderLink>,
    val orders: List<LedgerOrder>,
)

/** 讀取資料庫的全部紀錄 */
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
