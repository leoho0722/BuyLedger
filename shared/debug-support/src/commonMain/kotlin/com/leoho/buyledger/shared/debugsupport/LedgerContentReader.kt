package com.leoho.buyledger.shared.debugsupport

import com.leoho.buyledger.shared.data.CampaignRepository
import com.leoho.buyledger.shared.data.LookupRepository
import com.leoho.buyledger.shared.data.OrderRepository
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.RawCampaign
import com.leoho.buyledger.shared.data.RawFeeItem
import com.leoho.buyledger.shared.data.RawOrder
import com.leoho.buyledger.shared.data.RawOrderSource
import com.leoho.buyledger.shared.data.RawPaymentMethod
import com.leoho.buyledger.shared.data.RawReminderLink
import com.leoho.buyledger.shared.data.toRawCampaign
import com.leoho.buyledger.shared.data.toRawFeeItem
import com.leoho.buyledger.shared.data.toRawOrder
import com.leoho.buyledger.shared.data.toRawOrderSource
import com.leoho.buyledger.shared.data.toRawPaymentMethod
import com.leoho.buyledger.shared.data.toRawReminderLink
import kotlin.experimental.ExperimentalObjCRefinement
import kotlin.native.HiddenFromObjC

/**
 * 讓平台的測試讀回共用資料庫的內容，確認畫面或操作寫入了什麼
 *
 * 正式的畫面只從 Store 取得內容，不使用這個入口
 *
 * @property orders 訂單的讀取
 * @property campaigns 開團與提醒連結的讀取
 * @property lookups 主檔的讀取
 */
public class LedgerContentReader internal constructor(
    private val orders: OrderRepository,
    private val campaigns: CampaignRepository,
    private val lookups: LookupRepository,
) {

    /**
     * 讀取照片以外的全部內容
     *
     * @return 帳本的內容；有任何一種讀不出來時是 [ContentReadResult.Failed]，不會把讀取失敗當成沒有資料
     */
    public suspend fun read(): ContentReadResult {
        val savedOrders = orders.fetchOrders()
        val savedCampaigns = campaigns.fetchCampaigns()
        val savedLinks = campaigns.fetchReminderLinks()
        val lookupRead = lookups.fetchCatalog()
        val failures = listOf(savedOrders, savedCampaigns, savedLinks)
            .filterIsInstance<PersistenceResult.Failure>()
            .map { it.failure } + lookupRead.failures.values
        if (savedOrders !is PersistenceResult.Success ||
            savedCampaigns !is PersistenceResult.Success ||
            savedLinks !is PersistenceResult.Success ||
            failures.isNotEmpty()
        ) {
            return ContentReadResult.Failed(failures.joinToString())
        }
        val catalog = lookupRead.catalog
        return ContentReadResult.Loaded(
            LedgerContent(
                orders = savedOrders.value.map { it.toRawOrder() },
                campaigns = savedCampaigns.value.map { it.toRawCampaign() },
                reminderLinks = savedLinks.value.values.map { it.toRawReminderLink() },
                categories = catalog.categories,
                paymentMethods = catalog.paymentMethods.map { it.toRawPaymentMethod() },
                orderSources = catalog.orderSourceInfos.map { it.toRawOrderSource() },
                reconciliationStatuses = catalog.reconciliationStatuses,
                feeItems = catalog.feeItems.map { it.toRawFeeItem() },
            ),
        )
    }
}

/**
 * 建立 [LedgerContentReader]
 *
 * 建構子與這個函式都不輸出給 Swift，否則資料層的型別會跟著輸出
 *
 * @param orders 訂單的讀取
 * @param campaigns 開團與提醒連結的讀取
 * @param lookups 主檔的讀取
 * @return 新的 [LedgerContentReader]
 */
@OptIn(ExperimentalObjCRefinement::class)
@HiddenFromObjC
public fun makeContentReader(
    orders: OrderRepository,
    campaigns: CampaignRepository,
    lookups: LookupRepository,
): LedgerContentReader = LedgerContentReader(orders, campaigns, lookups)

/**
 * 帳本的內容，不含照片，各清單的順序和 repository 讀到的相同
 *
 * @property orders 訂單
 * @property campaigns 開團
 * @property reminderLinks 行事曆提醒，每個開團最多一筆，沒有固定的順序
 * @property categories 商品類別的名稱
 * @property paymentMethods 付款方式
 * @property orderSources 訂單來源
 * @property reconciliationStatuses 對帳狀態的名稱
 * @property feeItems 費用項目
 */
public data class LedgerContent(
    val orders: List<RawOrder>,
    val campaigns: List<RawCampaign>,
    val reminderLinks: List<RawReminderLink>,
    val categories: List<String>,
    val paymentMethods: List<RawPaymentMethod>,
    val orderSources: List<RawOrderSource>,
    val reconciliationStatuses: List<String>,
    val feeItems: List<RawFeeItem>,
)

/** 讀取帳本內容的結果 */
public sealed interface ContentReadResult {

    /**
     * 讀取成功
     *
     * @property content 帳本的內容
     */
    public data class Loaded(val content: LedgerContent) : ContentReadResult

    /**
     * 讀取失敗
     *
     * @property reason 原因，供測試紀錄使用
     */
    public data class Failed(val reason: String) : ContentReadResult
}
