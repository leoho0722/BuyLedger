package com.leoho.buyledger.shared.debugsupport

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.data.CampaignEdits
import com.leoho.buyledger.shared.data.CampaignRemoval
import com.leoho.buyledger.shared.data.CampaignSaveOutcome
import com.leoho.buyledger.shared.data.FeeItemWriteOutcome
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.LookupEdits
import com.leoho.buyledger.shared.data.LookupRenameOutcome
import com.leoho.buyledger.shared.data.OrderCreationOutcome
import com.leoho.buyledger.shared.data.OrderEdits
import com.leoho.buyledger.shared.data.OrderInput
import com.leoho.buyledger.shared.data.OrderMergeOutcome
import com.leoho.buyledger.shared.data.OrderSaveOutcome
import com.leoho.buyledger.shared.data.OrderSnapshot
import com.leoho.buyledger.shared.data.OrderSourceWriteOutcome
import com.leoho.buyledger.shared.data.OrderUpdateOutcome
import com.leoho.buyledger.shared.data.PaymentMethodEditResult
import com.leoho.buyledger.shared.data.PersistenceFailure
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.data.ReminderLinkSaveOutcome
import com.leoho.buyledger.shared.data.SeenOrder
import com.leoho.buyledger.shared.domain.FeeItemCollisionPolicy
import com.leoho.buyledger.shared.domain.LookupItemAddition
import com.leoho.buyledger.shared.domain.LookupItemRename
import com.leoho.buyledger.shared.domain.LookupKind
import com.leoho.buyledger.shared.domain.LookupManagedKind
import com.leoho.buyledger.shared.domain.OrderSourceCollisionPolicy

/** 共用 Store 要執行的寫入，依測試要分開指定的單位分組；開團提醒連結的寫入不在其中，替身不讓它失敗 */
public enum class LedgerWriteTarget {

    /** 新增商品類別 */
    CATEGORY_ADDITION,

    /** 刪除商品類別 */
    CATEGORY_REMOVAL,

    /** 其他主檔寫入，含商品類別的改名 */
    OTHER_LOOKUP,

    /** 開團的新增、更新、改名與刪除 */
    CAMPAIGN,

    /** 刪除訂單 */
    ORDER_REMOVAL,

    /** 新增訂單 */
    ORDER_CREATION,

    /** 儲存既有的訂單，不論照片有沒有改變 */
    ORDER_SAVE,

    /** 更改一筆或多筆訂單的狀態 */
    ORDER_STATUS_UPDATE,

    /** 更改收款狀態 */
    ORDER_RECEIPT_STATUS_UPDATE,

    /** 合併訂單 */
    ORDER_MERGE,
}

/** 決定共用 Store 的每次寫入要不要失敗；由平台實作，啟動參數的意思才只有一份 */
public interface LedgerWriteFault {

    /**
     * 每次寫入之前呼叫一次；要先等待再失敗時，等完才返回
     *
     * @param target 要執行的寫入
     * @return 這次寫入是否失敗；`false` 時照常寫入資料庫
     */
    public suspend fun shouldFail(target: LedgerWriteTarget): Boolean
}

/**
 * 建立寫入依 [fault] 失敗的開團操作，供 UI 測試顯示寫入失敗的畫面
 *
 * @param delegate 原本的開團操作
 * @param fault 決定每次寫入要不要失敗
 * @return 失敗以外的寫入、讀取與提醒連結都交給 [delegate] 的操作
 */
public fun makeFaultyCampaignEdits(delegate: CampaignEdits, fault: LedgerWriteFault): CampaignEdits =
    FaultyCampaignEdits(delegate, fault)

/**
 * 建立寫入依 [fault] 失敗的主檔操作，供 UI 測試顯示寫入失敗的畫面
 *
 * @param delegate 原本的主檔操作
 * @param fault 決定每次寫入要不要失敗
 * @return 失敗以外的寫入與讀取都交給 [delegate] 的操作
 */
public fun makeFaultyLookupEdits(delegate: LookupEdits, fault: LedgerWriteFault): LookupEdits =
    FaultyLookupEdits(delegate, fault)

/**
 * 建立寫入依 [fault] 失敗的訂單操作，供 UI 測試顯示寫入失敗的畫面
 *
 * @param delegate 原本的訂單操作
 * @param fault 決定每次寫入要不要失敗
 * @return 失敗以外的寫入與讀取都交給 [delegate] 的操作
 */
public fun makeFaultyOrderEdits(delegate: OrderEdits, fault: LedgerWriteFault): OrderEdits =
    FaultyOrderEdits(delegate, fault)

/**
 * 依 [fault] 回傳注入的寫入失敗，或執行 [write]
 *
 * @param T 寫入回傳值的型別
 * @param target 要執行的寫入
 * @param write 原本的寫入
 * @return 注入的失敗，或 [write] 的結果
 */
private suspend fun <T> LedgerWriteFault.attempt(
    target: LedgerWriteTarget,
    write: suspend () -> PersistenceResult<T>,
): PersistenceResult<T> = if (shouldFail(target)) {
    PersistenceResult.Failure(PersistenceFailure.SaveFailed(IllegalStateException("注入的寫入失敗")))
} else {
    write()
}

/**
 * 寫入依 [fault] 失敗的開團操作，讀取與提醒連結的寫入交給 [delegate]
 *
 * 逐一實作介面、不用 `by delegate`：介面新增寫入時編譯失敗，不會悄悄略過注入
 *
 * @property delegate 原本的開團操作
 * @property fault 決定每次寫入要不要失敗
 */
private class FaultyCampaignEdits(
    private val delegate: CampaignEdits,
    private val fault: LedgerWriteFault,
) : CampaignEdits {

    /**
     * 讀取全部開團，照常交給 [delegate]
     *
     * @return 原本的結果
     */
    override suspend fun fetchCurrentCampaigns(): PersistenceResult<List<Campaign>> = delegate.fetchCurrentCampaigns()

    /**
     * 讀取開團的提醒，照常交給 [delegate]
     *
     * @param campaignId 開團編號
     * @return 原本的結果
     */
    override suspend fun fetchCurrentReminderLink(campaignId: String): PersistenceResult<CampaignReminderLink?> =
        delegate.fetchCurrentReminderLink(campaignId)

    /**
     * 新增或更新開團，可能注入失敗
     *
     * @param campaign 要儲存的開團
     * @param base 編輯前讀到的開團，新增時為 `null`
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun saveCampaign(campaign: Campaign, base: Campaign?): PersistenceResult<CampaignSaveOutcome> =
        fault.attempt(LedgerWriteTarget.CAMPAIGN) { delegate.saveCampaign(campaign, base) }

    /**
     * 改名開團，可能注入失敗
     *
     * @param campaign 改名後的開團
     * @param base 改名前讀到的開團
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun renameCampaign(campaign: Campaign, base: Campaign): PersistenceResult<CampaignSaveOutcome> =
        fault.attempt(LedgerWriteTarget.CAMPAIGN) { delegate.renameCampaign(campaign, base) }

    /**
     * 刪除開團，可能注入失敗
     *
     * @param campaignId 要刪除的開團編號
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun removeCampaign(campaignId: String): PersistenceResult<CampaignRemoval?> =
        fault.attempt(LedgerWriteTarget.CAMPAIGN) { delegate.removeCampaign(campaignId) }

    /**
     * 新增或更新開團的提醒，照常交給 [delegate]
     *
     * @param link 開團的行事曆事件與提醒時間
     * @return 原本的結果
     */
    override suspend fun saveReminderLink(link: CampaignReminderLink): PersistenceResult<ReminderLinkSaveOutcome> =
        delegate.saveReminderLink(link)

    /**
     * 刪除開團的全部提醒，照常交給 [delegate]
     *
     * @param campaignId 開團編號
     * @return 原本的結果
     */
    override suspend fun removeReminderLink(campaignId: String): PersistenceResult<Unit> =
        delegate.removeReminderLink(campaignId)
}

/**
 * 寫入依 [fault] 失敗的訂單操作，讀取交給 [delegate]
 *
 * 逐一實作介面、不用 `by delegate`：介面新增寫入時編譯失敗，不會悄悄略過注入
 *
 * @property delegate 原本的訂單操作
 * @property fault 決定每次寫入要不要失敗
 */
private class FaultyOrderEdits(
    private val delegate: OrderEdits,
    private val fault: LedgerWriteFault,
) : OrderEdits {

    /**
     * 讀取一筆訂單，照常交給 [delegate]
     *
     * @param orderId 訂單編號
     * @return 原本的結果
     */
    override suspend fun fetchCurrentOrder(orderId: String): PersistenceResult<OrderSnapshot?> =
        delegate.fetchCurrentOrder(orderId)

    /**
     * 新增訂單，可能注入失敗
     *
     * @param input 要新增的訂單與照片
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun createOrder(input: OrderInput): PersistenceResult<OrderCreationOutcome> =
        fault.attempt(LedgerWriteTarget.ORDER_CREATION) { delegate.createOrder(input) }

    /**
     * 儲存訂單，照片維持不變，可能注入失敗
     *
     * @param input 要儲存的訂單，照片是目前保存的清單
     * @param base 編輯前讀到的訂單
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun saveOrder(input: OrderInput, base: LedgerOrder): PersistenceResult<OrderSaveOutcome> =
        fault.attempt(LedgerWriteTarget.ORDER_SAVE) { delegate.saveOrder(input, base) }

    /**
     * 儲存訂單並取代照片，可能注入失敗
     *
     * @param input 要儲存的訂單與照片
     * @param base 編輯前讀到的訂單
     * @param basePhotoHashes 編輯前讀到的照片雜湊
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun saveOrderPersistingPhotos(
        input: OrderInput,
        base: LedgerOrder,
        basePhotoHashes: List<String>,
    ): PersistenceResult<OrderSaveOutcome> = fault.attempt(LedgerWriteTarget.ORDER_SAVE) {
        delegate.saveOrderPersistingPhotos(input, base, basePhotoHashes)
    }

    /**
     * 更改訂單狀態，可能注入失敗
     *
     * @param orders 畫面上看到的訂單
     * @param status 新的狀態
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun updateStatus(
        orders: List<SeenOrder>,
        status: OrderStatus,
    ): PersistenceResult<OrderUpdateOutcome> =
        fault.attempt(LedgerWriteTarget.ORDER_STATUS_UPDATE) { delegate.updateStatus(orders, status) }

    /**
     * 更改收款狀態，可能注入失敗
     *
     * @param order 畫面上看到的訂單
     * @param receiptStatus 新的收款狀態
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun updateReceiptStatus(
        order: SeenOrder,
        receiptStatus: PaymentReceiptStatus,
    ): PersistenceResult<OrderUpdateOutcome> = fault.attempt(LedgerWriteTarget.ORDER_RECEIPT_STATUS_UPDATE) {
        delegate.updateReceiptStatus(order, receiptStatus)
    }

    /**
     * 刪除訂單，可能注入失敗
     *
     * @param orderId 要刪除的訂單編號
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun removeOrder(orderId: String): PersistenceResult<Unit> =
        fault.attempt(LedgerWriteTarget.ORDER_REMOVAL) { delegate.removeOrder(orderId) }

    /**
     * 合併訂單，可能注入失敗
     *
     * @param newOrder 合併後的訂單與照片
     * @param sources 被合併的訂單
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun mergeOrders(
        newOrder: OrderInput,
        sources: List<LedgerOrder>,
    ): PersistenceResult<OrderMergeOutcome> =
        fault.attempt(LedgerWriteTarget.ORDER_MERGE) { delegate.mergeOrders(newOrder, sources) }
}

/**
 * 寫入依 [fault] 失敗的主檔操作，讀取交給 [delegate]
 *
 * 逐一實作介面、不用 `by delegate`：介面新增寫入時編譯失敗，不會悄悄略過注入
 *
 * @property delegate 原本的主檔操作
 * @property fault 決定每次寫入要不要失敗
 */
private class FaultyLookupEdits(
    private val delegate: LookupEdits,
    private val fault: LedgerWriteFault,
) : LookupEdits {

    /**
     * 讀取全部主檔，照常交給 [delegate]
     *
     * @return 原本的結果
     */
    override suspend fun fetchCurrentCatalog(): LookupCatalogReadResult = delegate.fetchCurrentCatalog()

    /**
     * 計算使用付款方式的訂單數，照常交給 [delegate]
     *
     * @param paymentMethod 付款方式的名稱
     * @return 原本的結果
     */
    override suspend fun countOrders(paymentMethod: String): PersistenceResult<Int> =
        delegate.countOrders(paymentMethod)

    /**
     * 新增主檔項目，可能注入失敗
     *
     * @param kind 主檔的種類
     * @param addition 要新增的名稱與付款方式的分類
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun addItem(kind: LookupKind, addition: LookupItemAddition): PersistenceResult<LookupCatalog> {
        val target = if (kind == LookupKind.CATEGORY) {
            LedgerWriteTarget.CATEGORY_ADDITION
        } else {
            LedgerWriteTarget.OTHER_LOOKUP
        }
        return fault.attempt(target) { delegate.addItem(kind, addition) }
    }

    /**
     * 刪除主檔項目，可能注入失敗
     *
     * @param kind 主檔的種類
     * @param name 要刪除的名稱
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun removeItem(kind: LookupKind, name: String): PersistenceResult<LookupCatalog> {
        val target = if (kind == LookupKind.CATEGORY) {
            LedgerWriteTarget.CATEGORY_REMOVAL
        } else {
            LedgerWriteTarget.OTHER_LOOKUP
        }
        return fault.attempt(target) { delegate.removeItem(kind, name) }
    }

    /**
     * 改名主檔項目，可能注入失敗
     *
     * @param kind 主檔的種類
     * @param rename 原本的名稱與新名稱
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun renameItem(
        kind: LookupManagedKind,
        rename: LookupItemRename,
    ): PersistenceResult<LookupRenameOutcome?> =
        fault.attempt(LedgerWriteTarget.OTHER_LOOKUP) { delegate.renameItem(kind, rename) }

    /**
     * 更新付款方式，可能注入失敗
     *
     * @param base 開啟表單時讀到的付款方式
     * @param newName 新的名稱
     * @param flags 更新後的分類
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun applyPaymentMethodEdit(
        base: PaymentMethodInfo,
        newName: String,
        flags: PaymentMethodFlags,
    ): PersistenceResult<PaymentMethodEditResult?> =
        fault.attempt(LedgerWriteTarget.OTHER_LOOKUP) { delegate.applyPaymentMethodEdit(base, newName, flags) }

    /**
     * 新增費用項目，可能注入失敗
     *
     * @param feeItem 要新增的費用項目
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun addFeeItem(feeItem: FeeItemInfo): PersistenceResult<FeeItemWriteOutcome> =
        fault.attempt(LedgerWriteTarget.OTHER_LOOKUP) { delegate.addFeeItem(feeItem) }

    /**
     * 刪除費用項目，可能注入失敗
     *
     * @param name 費用項目的名稱
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun removeFeeItem(name: String): PersistenceResult<LookupCatalog> =
        fault.attempt(LedgerWriteTarget.OTHER_LOOKUP) { delegate.removeFeeItem(name) }

    /**
     * 更新費用項目，可能注入失敗
     *
     * @param base 開啟表單時讀到的費用項目
     * @param edited 更新後的內容
     * @param onCollision 撞名時的處理方式
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun updateFeeItem(
        base: FeeItemInfo,
        edited: FeeItemInfo,
        onCollision: FeeItemCollisionPolicy,
    ): PersistenceResult<FeeItemWriteOutcome> =
        fault.attempt(LedgerWriteTarget.OTHER_LOOKUP) { delegate.updateFeeItem(base, edited, onCollision) }

    /**
     * 更新訂單來源，可能注入失敗
     *
     * @param base 開啟表單時讀到的訂單來源
     * @param edited 更新後的內容
     * @param onCollision 撞名時的處理方式
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun updateOrderSource(
        base: OrderSourceInfo,
        edited: OrderSourceInfo,
        onCollision: OrderSourceCollisionPolicy,
    ): PersistenceResult<OrderSourceWriteOutcome> =
        fault.attempt(LedgerWriteTarget.OTHER_LOOKUP) { delegate.updateOrderSource(base, edited, onCollision) }

    /**
     * 讓訂單來源接受付款方式，可能注入失敗
     *
     * @param orderSourceName 訂單來源的名稱
     * @param addition 付款方式的名稱與分類
     * @return 注入的失敗，或原本的結果
     */
    override suspend fun addAcceptedPaymentMethod(
        orderSourceName: String,
        addition: LookupItemAddition,
    ): PersistenceResult<LookupCatalog> =
        fault.attempt(LedgerWriteTarget.OTHER_LOOKUP) { delegate.addAcceptedPaymentMethod(orderSourceName, addition) }
}
