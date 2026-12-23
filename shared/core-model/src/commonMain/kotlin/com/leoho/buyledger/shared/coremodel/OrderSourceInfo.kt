package com.leoho.buyledger.shared.coremodel

/**
 * 訂單來源主檔的一筆
 *
 * @property name 訂單來源名稱
 * @property fees 選擇這個來源時帶入的費用
 * @property acceptedPaymentMethods 這個來源接受的付款方式
 */
public data class OrderSourceInfo(
    val name: String,
    val fees: List<FeeItemValue>,
    val acceptedPaymentMethods: List<AcceptedPaymentMethod>,
)

/**
 * 訂單來源接受的一種付款方式
 *
 * @property paymentMethodName 付款方式名稱
 * @property fees 選擇這個付款方式時帶入的費用
 */
public data class AcceptedPaymentMethod(
    val paymentMethodName: String,
    val fees: List<FeeItemValue>,
)
