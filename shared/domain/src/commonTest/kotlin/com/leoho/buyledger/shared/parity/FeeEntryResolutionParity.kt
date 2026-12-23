@file:UseSerializers(
    DecimalSerializer::class,
    FeeCalculationSerializer::class,
    FeeRateBaseSerializer::class,
    FeeRoundingSerializer::class,
)

package com.leoho.buyledger.shared.parity

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.AcceptedPaymentMethod
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.FeeItemValue
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.FeeRounding
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.domain.OrderFeeEntryResolution
import com.leoho.buyledger.shared.domain.OrderFeeEntryResolver
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseSerializers

/** 新訂單、選擇訂單來源與付款方式時帶入的費用 */
internal object FeeEntryResolutionParity :
    ParitySubject<FeeEntryResolutionParity.Input, FeeEntryResolutionParity.Expected>(
        Input.serializer(),
        Expected.serializer(),
    ) {

    override fun compute(input: Input): Expected {
        val collator = parityNameCollator()
        val feeItems = input.feeItems.map(FeeItem::toFeeItemInfo)
        val orderSources = input.orderSources.map(OrderSource::toOrderSourceInfo)
        val resolution = resolve(input, feeItems, orderSources, collator)
        val orderSource = if (input.action == Action.SELECT_ORDER_SOURCE) input.target else input.orderSource
        return Expected(
            acceptedPaymentMethodNames = OrderFeeEntryResolver.acceptedPaymentMethodNames(
                orderSource,
                orderSources,
                collator,
            ),
            addableFeeItemNames = OrderFeeEntryResolver.addableFeeItems(feeItems, resolution.entries, collator)
                .map(FeeItemInfo::name),
            entries = resolution.entries.map(::ParityFeeEntry),
            paymentMethod = resolution.paymentMethod,
        )
    }

    private fun resolve(
        input: Input,
        feeItems: List<FeeItemInfo>,
        orderSources: List<OrderSourceInfo>,
        collator: NameCollator,
    ): OrderFeeEntryResolution {
        val entries = input.entries.map(ParityFeeEntry::toOrderFeeEntry)
        return when (input.action) {
            Action.ADD_FEE_ITEM -> OrderFeeEntryResolution(
                entries = OrderFeeEntryResolver.addingFeeItem(input.target, entries, feeItems, collator),
                paymentMethod = input.paymentMethod,
            )

            Action.NEW_ORDER -> OrderFeeEntryResolution(
                entries = OrderFeeEntryResolver.newOrderEntries(feeItems, collator),
                paymentMethod = input.paymentMethod,
            )

            Action.SELECT_ORDER_SOURCE -> OrderFeeEntryResolver.selectingOrderSource(
                orderSourceName = input.target,
                entries = entries,
                paymentMethod = input.paymentMethod,
                feeItems = feeItems,
                orderSources = orderSources,
            )

            Action.SELECT_PAYMENT_METHOD -> OrderFeeEntryResolution(
                entries = OrderFeeEntryResolver.selectingPaymentMethod(
                    paymentMethodName = input.target,
                    entries = entries,
                    orderSource = input.orderSource,
                    feeItems = feeItems,
                    orderSources = orderSources,
                ),
                paymentMethod = input.target,
            )
        }
    }

    @Serializable
    class Input(
        val action: Action,
        val target: String,
        val entries: List<ParityFeeEntry>,
        val orderSource: String,
        val paymentMethod: String,
        val feeItems: List<FeeItem>,
        val orderSources: List<OrderSource>,
    )

    @Serializable
    enum class Action {
        @SerialName("addFeeItem") ADD_FEE_ITEM,
        @SerialName("newOrder") NEW_ORDER,
        @SerialName("selectOrderSource") SELECT_ORDER_SOURCE,
        @SerialName("selectPaymentMethod") SELECT_PAYMENT_METHOD,
    }

    @Serializable
    class FeeItem(
        private val name: String,
        private val calculation: FeeCalculation,
        private val rateBase: FeeRateBase,
        private val rounding: FeeRounding,
        private val defaultValue: BigDecimal,
        private val appliesToNewOrders: Boolean,
    ) {
        fun toFeeItemInfo() =
            FeeItemInfo(name, calculation, rateBase, rounding, defaultValue, appliesToNewOrders)
    }

    @Serializable
    class FeeValue(private val feeItemName: String, private val value: BigDecimal) {
        fun toFeeItemValue() = FeeItemValue(feeItemName, value)
    }

    @Serializable
    class AcceptedMethod(private val paymentMethodName: String, private val fees: List<FeeValue>) {
        fun toAcceptedPaymentMethod() =
            AcceptedPaymentMethod(paymentMethodName, fees.map(FeeValue::toFeeItemValue))
    }

    @Serializable
    class OrderSource(
        private val name: String,
        private val fees: List<FeeValue>,
        private val acceptedPaymentMethods: List<AcceptedMethod>,
    ) {
        fun toOrderSourceInfo() = OrderSourceInfo(
            name = name,
            fees = fees.map(FeeValue::toFeeItemValue),
            acceptedPaymentMethods = acceptedPaymentMethods.map(AcceptedMethod::toAcceptedPaymentMethod),
        )
    }

    @Serializable
    class Expected(
        private val acceptedPaymentMethodNames: List<String>,
        private val addableFeeItemNames: List<String>,
        private val entries: List<ParityFeeEntry>,
        private val paymentMethod: String,
    )
}
