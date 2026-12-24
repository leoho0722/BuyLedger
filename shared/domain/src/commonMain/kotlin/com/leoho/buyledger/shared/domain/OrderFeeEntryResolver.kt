package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.FeeEntryOrigin
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.FeeItemValue
import com.leoho.buyledger.shared.coremodel.LookupNameOrdering
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderFeeEntry
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.nameKey

/** 新訂單、選擇訂單來源與選擇付款方式時帶入哪些費用 */
public object OrderFeeEntryResolver {

    /**
     * 列出新訂單帶入的費用
     *
     * @param feeItems 費用項目主檔
     * @param collator 名稱在畫面上的排序規則
     * @return 每個套用於新訂單的費用項目各一筆，數值是預設值、來源是 [FeeEntryOrigin.OTHER]，依名稱排序
     */
    public fun newOrderEntries(feeItems: List<FeeItemInfo>, collator: NameCollator): List<OrderFeeEntry> =
        feeItems
            .filter { it.appliesToNewOrders }
            .sortedWith(compareBy(LookupNameOrdering(collator)) { it.name })
            .map { OrderFeeEntry(it, value = it.defaultValue, origin = FeeEntryOrigin.OTHER) }

    /**
     * 依新選的訂單來源更新費用與付款方式
     *
     * 換掉舊來源與舊付款方式的費用；新來源接受目前的付款方式時保留付款方式並帶入這個組合的費用，不接受時清空
     *
     * @param orderSourceName 新選的訂單來源名稱
     * @param entries 目前的費用清單
     * @param paymentMethod 目前的付款方式名稱；還沒選時是空字串
     * @param feeItems 費用項目主檔
     * @param orderSources 訂單來源主檔；找不到新選的來源時不帶入費用，付款方式清空
     * @return 更新後的費用清單與付款方式
     */
    public fun selectingOrderSource(
        orderSourceName: String,
        entries: List<OrderFeeEntry>,
        paymentMethod: String,
        feeItems: List<FeeItemInfo>,
        orderSources: List<OrderSourceInfo>,
    ): OrderFeeEntryResolution {
        val source = orderSources.named(orderSourceName)
        val sourceEntries = entries
            .filter { it.origin != FeeEntryOrigin.ORDER_SOURCE }
            .applying(source?.fees.orEmpty(), FeeEntryOrigin.ORDER_SOURCE, feeItems)
            .filter { it.origin != FeeEntryOrigin.PAYMENT_METHOD }

        val fees = source?.fees(paymentMethod)
        if (paymentMethod.isEmpty() || fees == null) {
            return OrderFeeEntryResolution(sourceEntries, paymentMethod = "")
        }
        return OrderFeeEntryResolution(
            entries = sourceEntries.applying(fees, FeeEntryOrigin.PAYMENT_METHOD, feeItems),
            paymentMethod = paymentMethod,
        )
    }

    /**
     * 依新選的付款方式更新費用：換掉舊付款方式的費用，帶入目前訂單來源與它的組合
     *
     * @param paymentMethodName 新選的付款方式名稱
     * @param entries 目前的費用清單
     * @param orderSource 目前的訂單來源名稱
     * @param feeItems 費用項目主檔
     * @param orderSources 訂單來源主檔
     * @return 更新後的費用清單；目前的來源不在主檔或不接受這個付款方式時，只移除舊付款方式的費用
     */
    public fun selectingPaymentMethod(
        paymentMethodName: String,
        entries: List<OrderFeeEntry>,
        orderSource: String,
        feeItems: List<FeeItemInfo>,
        orderSources: List<OrderSourceInfo>,
    ): List<OrderFeeEntry> {
        val fees = orderSources.named(orderSource)?.fees(paymentMethodName).orEmpty()
        return entries
            .filter { it.origin != FeeEntryOrigin.PAYMENT_METHOD }
            .applying(fees, FeeEntryOrigin.PAYMENT_METHOD, feeItems)
    }

    /**
     * 列出訂單來源接受的付款方式
     *
     * @param orderSource 訂單來源名稱
     * @param orderSources 訂單來源主檔
     * @param collator 名稱在畫面上的排序規則
     * @return 付款方式名稱，依名稱排序；來源不在主檔時是空清單
     */
    public fun acceptedPaymentMethodNames(
        orderSource: String,
        orderSources: List<OrderSourceInfo>,
        collator: NameCollator,
    ): List<String> =
        orderSources.named(orderSource)?.acceptedPaymentMethods.orEmpty()
            .map { it.paymentMethodName }
            .sortedWith(LookupNameOrdering(collator))

    /**
     * 加入費用項目 [name]，數值是預設值、來源是 [FeeEntryOrigin.OTHER]，接在最後
     *
     * @param name 費用項目名稱
     * @param entries 目前的費用清單
     * @param feeItems 費用項目主檔
     * @param collator 名稱在畫面上的排序規則
     * @return 加入後的費用清單；已經有這筆費用或主檔沒有這個項目時和 [entries] 相同
     */
    public fun addingFeeItem(
        name: String,
        entries: List<OrderFeeEntry>,
        feeItems: List<FeeItemInfo>,
        collator: NameCollator,
    ): List<OrderFeeEntry> {
        val key = nameKey(name)
        val feeItem = addableFeeItems(feeItems, entries, collator).firstOrNull { nameKey(it.name) == key }
            ?: return entries
        return entries + OrderFeeEntry(feeItem, value = feeItem.defaultValue, origin = FeeEntryOrigin.OTHER)
    }

    /**
     * 列出還能加入的費用項目
     *
     * @param feeItems 費用項目主檔
     * @param entries 目前的費用清單
     * @param collator 名稱在畫面上的排序規則
     * @return 名稱還沒出現在 [entries] 的費用項目，依名稱排序
     */
    public fun addableFeeItems(
        feeItems: List<FeeItemInfo>,
        entries: List<OrderFeeEntry>,
        collator: NameCollator,
    ): List<FeeItemInfo> {
        val existingKeys = entries.map { nameKey(it.name) }.toSet()
        return feeItems
            .filter { nameKey(it.name) !in existingKeys }
            .sortedWith(compareBy(LookupNameOrdering(collator)) { it.name })
    }

    /**
     * 以 [nameKey] 比對名稱，找出訂單來源
     *
     * @param name 訂單來源名稱
     * @return 第一個符合的訂單來源；沒有時為 `null`
     */
    private fun List<OrderSourceInfo>.named(name: String): OrderSourceInfo? {
        val key = nameKey(name)
        return firstOrNull { nameKey(it.name) == key }
    }

    /**
     * 查出這個來源搭配付款方式時帶入的費用
     *
     * @param paymentMethod 付款方式名稱
     * @return 這個組合的費用，沒有設定時是空清單；不接受這個付款方式時為 `null`
     */
    private fun OrderSourceInfo.fees(paymentMethod: String): List<FeeItemValue>? {
        val key = nameKey(paymentMethod)
        return acceptedPaymentMethods.firstOrNull { nameKey(it.paymentMethodName) == key }?.fees
    }

    /**
     * 依序帶入 [fees]；同名費用就地取代，沒有時接在最後，主檔已刪除的項目略過
     *
     * @param fees 要帶入的費用數值
     * @param origin 帶入的費用標記的來源
     * @param feeItems 費用項目主檔，提供帶入費用的設定
     * @return 帶入後的費用清單
     */
    private fun List<OrderFeeEntry>.applying(
        fees: List<FeeItemValue>,
        origin: FeeEntryOrigin,
        feeItems: List<FeeItemInfo>,
    ): List<OrderFeeEntry> {
        val result = toMutableList()
        for (fee in fees) {
            val key = nameKey(fee.feeItemName)
            val feeItem = feeItems.firstOrNull { nameKey(it.name) == key } ?: continue
            val entry = OrderFeeEntry(feeItem, value = fee.value, origin = origin)
            val index = result.indexOfFirst { nameKey(it.name) == key }
            if (index < 0) result += entry else result[index] = entry
        }
        return result
    }
}

/**
 * 選擇訂單來源之後的結果
 *
 * @property entries 費用清單
 * @property paymentMethod 付款方式；新的來源不接受原本的付款方式時為空字串
 */
public data class OrderFeeEntryResolution(
    val entries: List<OrderFeeEntry>,
    val paymentMethod: String,
)
