package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.FeeItemValue
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.coremodel.nameKey

/**
 * 檢查訂單來源的設定
 *
 * 依序檢查自身的費用、各個接受的付款方式與它的費用，最後檢查同一費用項目是否同時設在兩邊；
 * 每個費用清單內逐筆檢查費用項目不存在、重複、數值不合法
 *
 * @param feeItems 費用項目主檔；同名時以第一筆的計算方式決定數值範圍
 * @param paymentMethods 付款方式主檔
 * @return 第一個違反的規則；全部符合時為 `null`
 */
public fun OrderSourceInfo.violation(
    feeItems: List<FeeItemInfo>,
    paymentMethods: List<PaymentMethodInfo>,
): OrderSourceConfigurationViolation? {
    val calculations = feeItems
        .groupBy { nameKey(it.name) }
        .mapValues { (_, sameName) -> sameName.first().calculation }
    feeListViolation(fees, calculations)?.let { return it }

    val knownPaymentMethodKeys = paymentMethods.map { nameKey(it.name) }.toSet()
    val seenPaymentMethodKeys = mutableSetOf<String>()
    for (accepted in acceptedPaymentMethods) {
        val key = nameKey(accepted.paymentMethodName)
        if (key !in knownPaymentMethodKeys) {
            return OrderSourceConfigurationViolation.UnknownPaymentMethod(accepted.paymentMethodName)
        }
        if (!seenPaymentMethodKeys.add(key)) {
            return OrderSourceConfigurationViolation.DuplicateAcceptedPaymentMethod(accepted.paymentMethodName)
        }
        feeListViolation(accepted.fees, calculations)?.let { return it }
    }

    val combinationKeys = acceptedPaymentMethods
        .flatMap { it.fees }
        .map { nameKey(it.feeItemName) }
        .toSet()
    return fees
        .firstOrNull { nameKey(it.feeItemName) in combinationKeys }
        ?.let { OrderSourceConfigurationViolation.FeeItemOnSourceAndPaymentMethod(it.feeItemName) }
}

/**
 * 檢查單一費用清單
 *
 * @param fees 要檢查的費用清單
 * @param calculations 各費用項目的計算方式，以費用項目名稱的 [nameKey] 為鍵
 * @return 第一個違反的規則；全部符合時為 `null`
 */
private fun feeListViolation(
    fees: List<FeeItemValue>,
    calculations: Map<String, FeeCalculation>,
): OrderSourceConfigurationViolation? {
    val seenKeys = mutableSetOf<String>()
    for (fee in fees) {
        val key = nameKey(fee.feeItemName)
        val calculation = calculations[key]
            ?: return OrderSourceConfigurationViolation.UnknownFeeItem(fee.feeItemName)
        if (!seenKeys.add(key)) return OrderSourceConfigurationViolation.DuplicateFeeItem(fee.feeItemName)
        if (!calculation.isValid(fee.value)) return OrderSourceConfigurationViolation.InvalidValue(fee.feeItemName)
    }
    return null
}

/** 訂單來源設定不合法的原因 */
public sealed interface OrderSourceConfigurationViolation {

    /**
     * 同一個費用項目同時設在訂單來源自身與某個接受的付款方式
     *
     * @property feeItemName 同時設在兩邊的費用項目名稱
     */
    public data class FeeItemOnSourceAndPaymentMethod(val feeItemName: String) : OrderSourceConfigurationViolation

    /**
     * 同一個費用項目在同一個費用清單出現多次
     *
     * @property feeItemName 重複的費用項目名稱
     */
    public data class DuplicateFeeItem(val feeItemName: String) : OrderSourceConfigurationViolation

    /**
     * 同一個付款方式在接受清單出現多次
     *
     * @property paymentMethodName 重複的付款方式名稱
     */
    public data class DuplicateAcceptedPaymentMethod(val paymentMethodName: String) : OrderSourceConfigurationViolation

    /**
     * 引用了費用項目主檔沒有的費用項目
     *
     * @property feeItemName 主檔沒有的費用項目名稱
     */
    public data class UnknownFeeItem(val feeItemName: String) : OrderSourceConfigurationViolation

    /**
     * 引用了付款方式主檔沒有的付款方式
     *
     * @property paymentMethodName 主檔沒有的付款方式名稱
     */
    public data class UnknownPaymentMethod(val paymentMethodName: String) : OrderSourceConfigurationViolation

    /**
     * 數值超出這個費用項目的計算方式允許的範圍
     *
     * @property feeItemName 數值不合法的費用項目名稱
     */
    public data class InvalidValue(val feeItemName: String) : OrderSourceConfigurationViolation
}

/** 訂單來源的寫入被業務規則拒絕的原因；被拒時不寫入任何資料 */
public sealed interface OrderSourceRejection {

    /** 名稱去掉頭尾空白後是空的 */
    public data object EmptyName : OrderSourceRejection

    /**
     * 設定不合法
     *
     * @property violation 第一個違反的規則
     */
    public data class InvalidConfiguration(val violation: OrderSourceConfigurationViolation) : OrderSourceRejection

    /** 改名的新名稱已被另一個訂單來源使用，且撞名時選擇拒絕 */
    public data object NameAlreadyUsed : OrderSourceRejection
}

/** 編輯訂單來源時，新名稱和另一個訂單來源撞名的處理方式 */
public enum class OrderSourceCollisionPolicy {

    /** 拒絕寫入 */
    REFUSE,

    /** 併入既有的訂單來源 */
    MERGE,
}
