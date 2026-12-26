package com.leoho.buyledger.shared.data.records

import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.data.RawFeeItem
import com.leoho.buyledger.shared.data.RawFeeValue
import com.leoho.buyledger.shared.data.RawOrderSource
import com.leoho.buyledger.shared.data.RawPaymentMethod
import com.leoho.buyledger.shared.data.toRawFeeItem
import com.leoho.buyledger.shared.data.toRawOrderSource
import com.leoho.buyledger.shared.data.toRawPaymentMethod

/**
 * 比對資料庫的主檔和呼叫端開啟表單時讀到的內容，兩者不同代表主檔已經在別處改過
 *
 * 名稱以 [nameKey] 比對；數值轉成正規化字串後比對，只差尾端的 0 視為相同
 */
internal object LookupBaseComparison {

    /**
     * 檢查費用項目是否還是呼叫端讀到的內容
     *
     * @param stored 資料庫目前的費用項目
     * @param base 呼叫端讀到的費用項目
     * @return 全部欄位都相同時為 `true`
     */
    fun isUnchanged(stored: FeeItemInfo, base: FeeItemInfo): Boolean =
        stored.comparableContent() == base.comparableContent()

    /**
     * 檢查訂單來源是否還是呼叫端讀到的內容；費用與付款方式的順序也要相同
     *
     * @param stored 資料庫目前的訂單來源
     * @param base 呼叫端讀到的訂單來源
     * @return 全部欄位都相同時為 `true`
     */
    fun isUnchanged(stored: OrderSourceInfo, base: OrderSourceInfo): Boolean =
        stored.comparableContent() == base.comparableContent()

    /**
     * 檢查付款方式是否還是呼叫端讀到的內容
     *
     * @param stored 資料庫目前的付款方式
     * @param base 呼叫端讀到的付款方式
     * @return 名稱與分類都相同時為 `true`
     */
    fun isUnchanged(stored: PaymentMethodInfo, base: PaymentMethodInfo): Boolean =
        stored.comparableContent() == base.comparableContent()

    /**
     * 轉成可以直接比較的內容
     *
     * @return 名稱換成比對用寫法的費用項目
     */
    private fun FeeItemInfo.comparableContent(): RawFeeItem = toRawFeeItem().copy(name = nameKey(name))

    /**
     * 轉成可以直接比較的內容
     *
     * @return 自身與引用的名稱都換成比對用寫法的訂單來源
     */
    private fun OrderSourceInfo.comparableContent(): RawOrderSource {
        fun comparable(fees: List<RawFeeValue>) = fees.map { it.copy(feeItemName = nameKey(it.feeItemName)) }

        val content = toRawOrderSource()
        return content.copy(
            name = nameKey(content.name),
            fees = comparable(content.fees),
            acceptedPaymentMethods = content.acceptedPaymentMethods.map {
                it.copy(paymentMethodName = nameKey(it.paymentMethodName), fees = comparable(it.fees))
            },
        )
    }

    /**
     * 轉成可以直接比較的內容
     *
     * @return 名稱換成比對用寫法的付款方式
     */
    private fun PaymentMethodInfo.comparableContent(): RawPaymentMethod =
        toRawPaymentMethod().copy(name = nameKey(name))
}
