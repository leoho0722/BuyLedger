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

    /** 新訂單的費用：每個套用於新訂單的費用項目各一筆，數值是預設值，依名稱排序 */
    public fun newOrderEntries(feeItems: List<FeeItemInfo>, collator: NameCollator): List<OrderFeeEntry> =
        feeItems
            .filter { it.appliesToNewOrders }
            .sortedWith(compareBy(LookupNameOrdering(collator)) { it.name })
            .map { OrderFeeEntry(it, value = it.defaultValue, origin = FeeEntryOrigin.OTHER) }

    /**
     * 選擇訂單來源之後的費用與付款方式
     *
     * 換掉舊來源的費用；新來源接受目前的付款方式時保留付款方式並帶入這個組合的費用，不接受時清空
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

    /** 選擇付款方式之後的費用：換掉舊付款方式的費用，帶入目前訂單來源與它的組合 */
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

    /** 訂單來源接受的付款方式名稱，依名稱排序；來源不在主檔時是空清單 */
    public fun acceptedPaymentMethodNames(
        orderSource: String,
        orderSources: List<OrderSourceInfo>,
        collator: NameCollator,
    ): List<String> =
        orderSources.named(orderSource)?.acceptedPaymentMethods.orEmpty()
            .map { it.paymentMethodName }
            .sortedWith(LookupNameOrdering(collator))

    /** 加入費用項目 [name]，數值是預設值，接在最後；已經有這筆費用或主檔沒有這個項目時不變 */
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

    /** 還沒加入 [entries] 的費用項目，依名稱排序 */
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

    private fun List<OrderSourceInfo>.named(name: String): OrderSourceInfo? {
        val key = nameKey(name)
        return firstOrNull { nameKey(it.name) == key }
    }

    /** 這個來源搭配 [paymentMethod] 時的費用；不接受這個付款方式時為 `null` */
    private fun OrderSourceInfo.fees(paymentMethod: String): List<FeeItemValue>? {
        val key = nameKey(paymentMethod)
        return acceptedPaymentMethods.firstOrNull { nameKey(it.paymentMethodName) == key }?.fees
    }

    /** 依序帶入 [fees]；同名費用就地取代，沒有時接在最後，主檔已刪除的項目略過 */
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
