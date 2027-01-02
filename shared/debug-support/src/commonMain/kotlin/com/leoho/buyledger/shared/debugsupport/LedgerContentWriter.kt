package com.leoho.buyledger.shared.debugsupport

import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.enumFromStoredValue
import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.data.CampaignRepository
import com.leoho.buyledger.shared.data.CampaignSaveOutcome
import com.leoho.buyledger.shared.data.DatabaseHandle
import com.leoho.buyledger.shared.data.FeeItemWriteOutcome
import com.leoho.buyledger.shared.data.InsertDatasetResult
import com.leoho.buyledger.shared.data.LedgerDatasetRepository
import com.leoho.buyledger.shared.data.LedgerLifecycleApi
import com.leoho.buyledger.shared.data.LookupRepository
import com.leoho.buyledger.shared.data.OrderCreationOutcome
import com.leoho.buyledger.shared.data.OrderInput
import com.leoho.buyledger.shared.data.OrderRepository
import com.leoho.buyledger.shared.data.OrderSaveOutcome
import com.leoho.buyledger.shared.data.OrderSourceWriteOutcome
import com.leoho.buyledger.shared.data.OrderUpdateOutcome
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.RawCampaign
import com.leoho.buyledger.shared.data.RawFeeItem
import com.leoho.buyledger.shared.data.RawOrder
import com.leoho.buyledger.shared.data.RawOrderSource
import com.leoho.buyledger.shared.data.RawPaymentMethod
import com.leoho.buyledger.shared.data.RawReminderLink
import com.leoho.buyledger.shared.data.ReminderLinkSaveOutcome
import com.leoho.buyledger.shared.data.SeenOrder
import com.leoho.buyledger.shared.data.checksum.LedgerDataset
import com.leoho.buyledger.shared.data.photo.PhotoInput
import com.leoho.buyledger.shared.data.toCampaign
import com.leoho.buyledger.shared.data.toCampaignReminderLink
import com.leoho.buyledger.shared.data.toFeeItemInfo
import com.leoho.buyledger.shared.data.toLedgerOrder
import com.leoho.buyledger.shared.data.toOrderSourceInfo
import com.leoho.buyledger.shared.data.toPaymentMethodInfo
import com.leoho.buyledger.shared.domain.FeeItemCollisionPolicy
import com.leoho.buyledger.shared.domain.LookupItemAddition
import com.leoho.buyledger.shared.domain.LookupKind
import com.leoho.buyledger.shared.domain.OrderSourceCollisionPolicy
import kotlin.experimental.ExperimentalObjCRefinement
import kotlin.native.HiddenFromObjC

/**
 * 讓平台的測試逐筆放進或移除共用資料庫的內容
 *
 * 寫入和正式的操作走同一個寫入器，已經建立的 Store 會收到變更。每個 `put` 都以傳入的內容取代同一筆紀錄，
 * 沒有這筆紀錄時新增；內容被業務規則擋下時不寫入，並回報原因
 *
 * @property dataset 整份帳本的寫入
 * @property orders 訂單的讀寫
 * @property campaigns 開團與提醒連結的讀寫
 * @property lookups 主檔的讀寫
 */
public class LedgerContentWriter internal constructor(
    private val dataset: LedgerDatasetRepository,
    private val orders: OrderRepository,
    private val campaigns: CampaignRepository,
    private val lookups: LookupRepository,
) {

    /**
     * 放進一筆訂單
     *
     * @param order 訂單
     * @param stagedPhotoPaths 照片暫存檔的路徑，依顯示的順序；取代這筆訂單原本的全部照片
     * @return 寫入的結果
     */
    public suspend fun putOrder(order: RawOrder, stagedPhotoPaths: List<String>): ContentWriteResult = attempt {
        val input = OrderInput(order.toLedgerOrder().valueOrThrow(), stagedPhotoPaths.map(PhotoInput::Staged))
        val current = orders.fetchCurrentOrder(order.id).valueOrThrow()
        if (current == null) {
            val outcome = orders.createOrder(input).valueOrThrow()
            requireWritten(outcome is OrderCreationOutcome.Created, outcome)
        } else {
            val hashes = current.photos.map { it.sha256 }
            val outcome = orders.saveOrderPersistingPhotos(input, current.order, hashes).valueOrThrow()
            requireWritten(outcome is OrderSaveOutcome.Saved, outcome)
        }
    }

    /**
     * 只改一筆訂單的狀態
     *
     * @param orderId 訂單編號
     * @param status 新狀態的保存值
     * @return 寫入的結果；沒有這筆訂單時是失敗
     */
    public suspend fun updateOrderStatus(orderId: String, status: String): ContentWriteResult = attempt {
        val newStatus = enumFromStoredValue<OrderStatus>(status).getOrElse { throw ContentRejectedException("$it") }
        val current = orders.fetchCurrentOrder(orderId).valueOrThrow()
            ?: throw ContentRejectedException("沒有訂單 $orderId")
        val outcome = orders.updateStatus(listOf(SeenOrder(orderId, current.order.status)), newStatus).valueOrThrow()
        requireWritten(outcome is OrderUpdateOutcome.Updated, outcome)
    }

    /**
     * 刪除一筆訂單
     *
     * @param orderId 訂單編號；不存在時不改變內容
     * @return 寫入的結果
     */
    public suspend fun removeOrder(orderId: String): ContentWriteResult =
        attempt { orders.removeOrder(orderId).valueOrThrow() }

    /**
     * 放進一筆開團，名稱改變時訂單上的名稱跟著改
     *
     * @param campaign 開團
     * @return 寫入的結果；名稱已經被另一筆開團使用時是失敗
     */
    public suspend fun putCampaign(campaign: RawCampaign): ContentWriteResult = attempt {
        val edited = campaign.toCampaign().valueOrThrow()
        val current = campaigns.fetchCurrentCampaigns().valueOrThrow().firstOrNull { it.id == edited.id }
        val saved = if (current == null || nameKey(current.name) == nameKey(edited.name)) {
            campaigns.saveCampaign(edited, current)
        } else {
            campaigns.renameCampaign(edited, current)
        }
        val outcome = saved.valueOrThrow()
        requireWritten(outcome is CampaignSaveOutcome.Saved, outcome)
    }

    /**
     * 像匯入之前的帳本一樣放進新的開團，允許名稱相同
     *
     * 匯入的帳本可能有同名的開團，[putCampaign] 會擋下它們。這裡不和其他寫入排隊，不要和它們同時呼叫
     *
     * @param campaigns 開團，編號都還不存在
     * @return 寫入的結果；編號已經存在時是失敗
     */
    @OptIn(LedgerLifecycleApi::class)
    public suspend fun importCampaigns(campaigns: List<RawCampaign>): ContentWriteResult = attempt {
        val outcome = dataset.insertAll(
            LedgerDataset(
                categories = emptyList(),
                paymentMethods = emptyList(),
                orderSources = emptyList(),
                reconciliationStatuses = emptyList(),
                feeItems = emptyList(),
                campaigns = campaigns.map { it.toCampaign().valueOrThrow() },
                reminderLinks = emptyList(),
                orders = emptyList(),
            ),
        )
        requireWritten(outcome is InsertDatasetResult.Inserted, outcome)
    }

    /**
     * 刪除一筆開團，訂單上的名稱與提醒連結一起移除
     *
     * @param campaignId 開團編號；不存在時不改變內容
     * @return 寫入的結果
     */
    public suspend fun removeCampaign(campaignId: String): ContentWriteResult =
        attempt { campaigns.removeCampaign(campaignId).valueOrThrow() }

    /**
     * 放進一筆開團的提醒連結
     *
     * @param link 提醒連結
     * @return 寫入的結果；開團不存在時是失敗
     */
    public suspend fun putReminderLink(link: RawReminderLink): ContentWriteResult = attempt {
        val outcome = campaigns.saveReminderLink(link.toCampaignReminderLink()).valueOrThrow()
        requireWritten(outcome is ReminderLinkSaveOutcome.Saved, outcome)
    }

    /**
     * 放進一個商品類別
     *
     * @param name 類別的名稱
     * @return 寫入的結果
     */
    public suspend fun putCategory(name: String): ContentWriteResult =
        attempt { lookups.addItem(LookupKind.CATEGORY, namedItem(name)).valueOrThrow() }

    /**
     * 刪除一個商品類別，訂單保留原本的名稱
     *
     * @param name 類別的名稱；不存在時不改變內容
     * @return 寫入的結果
     */
    public suspend fun removeCategory(name: String): ContentWriteResult =
        attempt { lookups.removeItem(LookupKind.CATEGORY, name).valueOrThrow() }

    /**
     * 放進一個對帳狀態
     *
     * @param name 對帳狀態的名稱
     * @return 寫入的結果
     */
    public suspend fun putReconciliationStatus(name: String): ContentWriteResult =
        attempt { lookups.addItem(LookupKind.RECONCILIATION_STATUS, namedItem(name)).valueOrThrow() }

    /**
     * 放進一個付款方式
     *
     * @param paymentMethod 付款方式與分類；名稱已存在時只改分類，不改使用它的訂單
     * @return 寫入的結果
     */
    public suspend fun putPaymentMethod(paymentMethod: RawPaymentMethod): ContentWriteResult = attempt {
        val info = paymentMethod.toPaymentMethodInfo()
        lookups.addItem(LookupKind.PAYMENT_METHOD, LookupItemAddition(info.name, info.flags)).valueOrThrow()
    }

    /**
     * 放進一個費用項目
     *
     * @param feeItem 費用項目
     * @return 寫入的結果；值不合法，或計算方式被訂單來源引用而不能改時是失敗
     */
    public suspend fun putFeeItem(feeItem: RawFeeItem): ContentWriteResult = attempt {
        val edited = feeItem.toFeeItemInfo().valueOrThrow()
        val current = lookups
            .fetchCurrentCatalog()
            .catalog.feeItems
            .firstOrNull { nameKey(it.name) == nameKey(edited.name) }
        val written = if (current == null) {
            lookups.addFeeItem(edited)
        } else {
            lookups.updateFeeItem(current, edited, FeeItemCollisionPolicy.REFUSE)
        }
        val outcome = written.valueOrThrow()
        requireWritten(outcome is FeeItemWriteOutcome.Written, outcome)
    }

    /**
     * 放進一個訂單來源與它的設定
     *
     * @param orderSource 訂單來源；引用的費用項目與付款方式要先放進主檔
     * @return 寫入的結果；設定不合法時是失敗
     */
    public suspend fun putOrderSource(orderSource: RawOrderSource): ContentWriteResult = attempt {
        val edited = orderSource.toOrderSourceInfo().valueOrThrow()
        val catalog = lookups.addItem(LookupKind.ORDER_SOURCE, namedItem(edited.name)).valueOrThrow()
        val current = catalog.orderSourceInfos.firstOrNull { nameKey(it.name) == nameKey(edited.name) }
            ?: throw ContentRejectedException("沒有新增訂單來源「${edited.name}」")
        val outcome = lookups.updateOrderSource(current, edited, OrderSourceCollisionPolicy.REFUSE).valueOrThrow()
        requireWritten(outcome is OrderSourceWriteOutcome.Written, outcome)
    }

    /**
     * 刪除一個訂單來源，訂單保留原本的名稱
     *
     * @param name 訂單來源的名稱；不存在時不改變內容
     * @return 寫入的結果
     */
    public suspend fun removeOrderSource(name: String): ContentWriteResult =
        attempt { lookups.removeItem(LookupKind.ORDER_SOURCE, name).valueOrThrow() }

    /**
     * 讓訂單來源接受一個付款方式，兩者不存在時都新增
     *
     * @param orderSourceName 訂單來源的名稱
     * @param paymentMethod 付款方式；已存在時保留原本的分類
     * @return 寫入的結果
     */
    public suspend fun acceptPaymentMethod(
        orderSourceName: String,
        paymentMethod: RawPaymentMethod,
    ): ContentWriteResult = attempt {
        val info = paymentMethod.toPaymentMethodInfo()
        lookups.addAcceptedPaymentMethod(orderSourceName, LookupItemAddition(info.name, info.flags)).valueOrThrow()
    }

    /**
     * 執行一次寫入，並把沒有寫入的原因轉成結果
     *
     * @param write 沒有寫入時丟出 [ContentRejectedException] 的寫入
     * @return 寫入的結果
     */
    private inline fun attempt(write: () -> Unit): ContentWriteResult = try {
        write()
        ContentWriteResult.Written
    } catch (rejection: ContentRejectedException) {
        ContentWriteResult.Failed(rejection.reason)
    }

    /**
     * 組成只有名稱的主檔項目
     *
     * @param name 名稱
     * @return 沒有付款方式分類的項目
     */
    private fun namedItem(name: String): LookupItemAddition =
        LookupItemAddition(name, PaymentMethodFlags(isCardless = false, isBankTransfer = false))

    /**
     * 確認內容已經寫入
     *
     * @param isWritten 是否已經寫入
     * @param outcome 寫入的結果，沒有寫入時當作原因
     * @throws ContentRejectedException 沒有寫入
     */
    private fun requireWritten(isWritten: Boolean, outcome: Any) {
        if (!isWritten) throw ContentRejectedException("$outcome")
    }

    /**
     * 取出讀寫成功的內容
     *
     * @param T 內容的型別
     * @return 讀寫成功的內容
     * @throws ContentRejectedException 讀寫失敗
     */
    private fun <T> PersistenceResult<T>.valueOrThrow(): T = when (this) {
        is PersistenceResult.Success -> value
        is PersistenceResult.Failure -> throw ContentRejectedException("$failure")
    }
}

/**
 * 建立 [LedgerContentWriter]
 *
 * 建構子與這個函式都不輸出給 Swift，否則資料層的型別會跟著輸出
 *
 * @param handle 共用資料庫的連線
 * @param orders 訂單的讀寫
 * @param campaigns 開團與提醒連結的讀寫
 * @param lookups 主檔的讀寫
 * @return 新的寫入器
 */
@OptIn(ExperimentalObjCRefinement::class)
@HiddenFromObjC
public fun makeContentWriter(
    handle: DatabaseHandle,
    orders: OrderRepository,
    campaigns: CampaignRepository,
    lookups: LookupRepository,
): LedgerContentWriter = LedgerContentWriter(LedgerDatasetRepository(handle), orders, campaigns, lookups)

/** 放進或移除一筆內容的結果 */
public sealed interface ContentWriteResult {

    /** 已經寫入，或本來就不需要改變 */
    public data object Written : ContentWriteResult

    /**
     * 沒有寫入
     *
     * @property reason 原因，供測試紀錄使用
     */
    public data class Failed(val reason: String) : ContentWriteResult
}

/**
 * 內容沒有寫入，只在這個檔案內使用
 *
 * @property reason 原因
 */
private class ContentRejectedException(val reason: String) : Exception(reason)
