package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import kotlinx.serialization.Serializable

/** 付款方式的分類在對照檔的形式，欄位意義見 [PaymentMethodFlags] */
@Serializable
internal class ParityPaymentMethodFlags(
    private val isCardless: Boolean,
    private val isBankTransfer: Boolean,
) {

    /** 轉成公式使用的分類 */
    fun toPaymentMethodFlags() = PaymentMethodFlags(isCardless = isCardless, isBankTransfer = isBankTransfer)
}
