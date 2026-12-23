@file:UseSerializers(
    DecimalSerializer::class,
    OrderStatusSerializer::class,
    PaymentReceiptStatusSerializer::class,
)

package com.leoho.buyledger.shared.parity

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.domain.applyingPaymentMethodFlags
import com.leoho.buyledger.shared.domain.merged
import com.leoho.buyledger.shared.domain.removingCampaign
import com.leoho.buyledger.shared.domain.renamingCampaign
import com.leoho.buyledger.shared.domain.renamingCategory
import com.leoho.buyledger.shared.domain.renamingFeeItem
import kotlin.time.Instant
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseSerializers

// spectra-scenario: financial-formula-parity / Merging two proportional fee entries
// spectra-scenario: financial-formula-parity / Merging two orders with the same rate
// spectra-scenario: financial-formula-parity / A weighted rate that rounding twice would change
/** 合併訂單、套用付款方式分類，以及主檔改名與刪除時的訂單變換 */
internal object OrderMutationParity :
    ParitySubject<OrderMutationParity.Input, OrderMutationParity.Expected>(
        Input.serializer(),
        Expected.serializer(),
    ) {

    override fun compute(input: Input): Expected {
        val order = input.order.toLedgerOrder()
        val result = when (input.action) {
            Action.APPLY_PAYMENT_METHOD_FLAGS ->
                order.applyingPaymentMethodFlags(requireNotNull(input.paymentMethodFlags).toPaymentMethodFlags())

            Action.MERGE -> order.merged(
                secondary = requireNotNull(input.secondaryOrder).toLedgerOrder(),
                now = Instant.fromEpochMilliseconds(requireNotNull(input.nowEpochMillis)),
                isCardless = requireNotNull(input.cardlessPaymentMethods)::contains,
            )

            Action.REBUILD -> requireNotNull(input.rebuild).applyTo(order)
            Action.REMOVE_CAMPAIGN -> order.removingCampaign(input.requiredName)
            Action.RENAME_CAMPAIGN -> order.renamingCampaign(input.requiredOldName, input.requiredNewName)
            Action.RENAME_CATEGORY -> order.renamingCategory(input.requiredOldName, input.requiredNewName)
            Action.RENAME_FEE_ITEM -> order.renamingFeeItem(input.requiredOldName, input.requiredNewName)
            Action.RENAME_ORDER_SOURCE -> order.copy(orderSource = input.requiredName)
            Action.RENAME_PAYMENT_METHOD -> order.copy(paymentMethod = input.requiredName)
            Action.RENAME_RECONCILIATION_STATUS -> order.copy(reconciliationStatus = input.requiredName)
        }
        return Expected(ParityOrder(result))
    }

    @Serializable
    class Input(
        val action: Action,
        val order: ParityOrder,
        val secondaryOrder: ParityOrder?,
        val nowEpochMillis: Long?,
        val cardlessPaymentMethods: List<String>?,
        val rebuild: Rebuild?,
        val paymentMethodFlags: ParityPaymentMethodFlags?,
        private val name: String?,
        private val oldName: String?,
        private val newName: String?,
    ) {
        val requiredName: String
            get() = requireNotNull(name)

        val requiredOldName: String
            get() = requireNotNull(oldName)

        val requiredNewName: String
            get() = requireNotNull(newName)
    }

    @Serializable
    enum class Action {
        @SerialName("applyPaymentMethodFlags") APPLY_PAYMENT_METHOD_FLAGS,
        @SerialName("merge") MERGE,
        @SerialName("rebuild") REBUILD,
        @SerialName("removeCampaign") REMOVE_CAMPAIGN,
        @SerialName("renameCampaign") RENAME_CAMPAIGN,
        @SerialName("renameCategory") RENAME_CATEGORY,
        @SerialName("renameFeeItem") RENAME_FEE_ITEM,
        @SerialName("renameOrderSource") RENAME_ORDER_SOURCE,
        @SerialName("renamePaymentMethod") RENAME_PAYMENT_METHOD,
        @SerialName("renameReconciliationStatus") RENAME_RECONCILIATION_STATUS,
    }

    /** 要覆寫的欄位，`null` 的欄位沿用原訂單 */
    @Serializable
    class Rebuild(
        private val id: String?,
        private val status: OrderStatus?,
        private val chargedAmount: BigDecimal?,
        private val paymentReceiptStatus: PaymentReceiptStatus?,
    ) {
        fun applyTo(order: LedgerOrder) = order.copy(
            id = id ?: order.id,
            status = status ?: order.status,
            chargedAmount = chargedAmount ?: order.chargedAmount,
            paymentReceiptStatus = paymentReceiptStatus ?: order.paymentReceiptStatus,
        )
    }

    @Serializable
    class Expected(private val order: ParityOrder)
}
