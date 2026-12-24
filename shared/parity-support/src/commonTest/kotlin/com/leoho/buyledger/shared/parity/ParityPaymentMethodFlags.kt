package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.coremodel.PaymentMethodFlags
import kotlinx.serialization.Serializable

/**
 * 付款方式的分類在對照檔的形式，欄位意義見 [PaymentMethodFlags]
 *
 * @property isCardless 是否為無卡付款
 * @property isBankTransfer 是否為銀行匯款
 */
@Serializable
internal class ParityPaymentMethodFlags(
    private val isCardless: Boolean,
    private val isBankTransfer: Boolean,
) {

    /**
     * 轉成公式使用的分類
     *
     * @return 欄位相同的 [PaymentMethodFlags]
     */
    fun toPaymentMethodFlags() = PaymentMethodFlags(isCardless = isCardless, isBankTransfer = isBankTransfer)
}
