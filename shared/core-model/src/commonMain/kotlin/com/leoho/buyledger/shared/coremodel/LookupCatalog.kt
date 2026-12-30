package com.leoho.buyledger.shared.coremodel

/**
 * 五種主檔的內容，各清單保留讀出時的順序
 *
 * @property orderSourceInfos 訂單來源，含各自的費用與接受的付款方式
 * @property categories 商品類別名稱
 * @property paymentMethods 付款方式
 * @property reconciliationStatuses 對帳狀態名稱
 * @property feeItems 費用項目
 */
public data class LookupCatalog(
    val orderSourceInfos: List<OrderSourceInfo> = emptyList(),
    val categories: List<String> = emptyList(),
    val paymentMethods: List<PaymentMethodInfo> = emptyList(),
    val reconciliationStatuses: List<String> = emptyList(),
    val feeItems: List<FeeItemInfo> = emptyList(),
) {

    /** 訂單來源名稱，順序和 [orderSourceInfos] 相同 */
    public val orderSourceNames: List<String>
        get() = orderSourceInfos.map { it.name }
}
