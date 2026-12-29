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

    /**
     * 依 [Input.action] 算出費用清單與付款方式，並列出接受的付款方式與還能加入的費用
     *
     * 接受的付款方式以目前的訂單來源為準，選擇訂單來源時改用選擇的來源
     *
     * @param input 案例的輸入
     * @return 費用清單、付款方式，以及接受的付款方式與還能加入的費用名稱
     */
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
            addableFeeItemNames = OrderFeeEntryResolver
                .addableFeeItems(feeItems, resolution.entries, collator)
                .map(FeeItemInfo::name),
            entries = resolution.entries.map(::ParityFeeEntry),
            paymentMethod = resolution.paymentMethod,
        )
    }

    /**
     * 依動作套用對應的費用規則
     *
     * @param input 案例的輸入
     * @param feeItems 轉成 [FeeItemInfo] 的費用項目主檔
     * @param orderSources 轉成 [OrderSourceInfo] 的訂單來源主檔
     * @param collator 名稱在畫面上的排序規則
     * @return 動作之後的費用清單與付款方式
     */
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

    /**
     * 新訂單、加入費用、選擇訂單來源或選擇付款方式的輸入，各動作只取用需要的欄位
     *
     * @property action 要套用的動作
     * @property target 動作的對象名稱：加入的費用、選擇的訂單來源或付款方式；新訂單不使用
     * @property entries 目前的費用清單
     * @property orderSource 目前的訂單來源名稱；選擇訂單來源時不用，改用 [target]
     * @property paymentMethod 目前的付款方式名稱；還沒選時是空字串
     * @property feeItems 費用項目主檔
     * @property orderSources 訂單來源主檔
     */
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

    /** 要套用的動作，各自對應 [OrderFeeEntryResolver] 的一個函式 */
    @Serializable
    enum class Action {

        /** 加入費用項目；已有同名的費用，或主檔沒有這個項目時清單不變 */
        @SerialName("addFeeItem")
        ADD_FEE_ITEM,

        /** 新訂單，帶入自動帶入的費用，數值是預設值 */
        @SerialName("newOrder")
        NEW_ORDER,

        /** 選擇訂單來源，換掉舊來源與付款方式的費用；新來源不接受目前的付款方式時，付款方式清空 */
        @SerialName("selectOrderSource")
        SELECT_ORDER_SOURCE,

        /** 選擇付款方式，換掉舊付款方式的費用，帶入目前來源搭配它的費用；來源不接受時只移除舊費用 */
        @SerialName("selectPaymentMethod")
        SELECT_PAYMENT_METHOD,
    }

    /**
     * 費用項目在對照檔的形式，欄位意義見 [FeeItemInfo]
     *
     * @property name 費用項目名稱
     * @property calculation 計算方式
     * @property rateBase 比例基準；固定金額時不使用
     * @property rounding 尾數處理方式
     * @property defaultValue 預設值；比例存小數，固定金額存新台幣金額
     * @property appliesToNewOrders 新訂單是否自動帶入
     */
    @Serializable
    class FeeItem(
        private val name: String,
        private val calculation: FeeCalculation,
        private val rateBase: FeeRateBase,
        private val rounding: FeeRounding,
        private val defaultValue: BigDecimal,
        private val appliesToNewOrders: Boolean,
    ) {

        /**
         * 轉成公式使用的費用項目
         *
         * @return 欄位相同的 [FeeItemInfo]
         */
        fun toFeeItemInfo() = FeeItemInfo(name, calculation, rateBase, rounding, defaultValue, appliesToNewOrders)
    }

    /**
     * 費用數值在對照檔的形式，欄位意義見 [FeeItemValue]
     *
     * @property feeItemName 費用項目名稱
     * @property value 比例存小數，固定金額存新台幣金額
     */
    @Serializable
    class FeeValue(private val feeItemName: String, private val value: BigDecimal) {

        /**
         * 轉成公式使用的費用數值
         *
         * @return 欄位相同的 [FeeItemValue]
         */
        fun toFeeItemValue() = FeeItemValue(feeItemName, value)
    }

    /**
     * 訂單來源接受的付款方式在對照檔的形式，欄位意義見 [AcceptedPaymentMethod]
     *
     * @property paymentMethodName 付款方式名稱
     * @property fees 選擇這個付款方式時帶入的費用
     */
    @Serializable
    class AcceptedMethod(private val paymentMethodName: String, private val fees: List<FeeValue>) {

        /**
         * 轉成公式使用的付款方式
         *
         * @return 欄位相同的 [AcceptedPaymentMethod]，費用逐筆轉換
         */
        fun toAcceptedPaymentMethod() = AcceptedPaymentMethod(paymentMethodName, fees.map(FeeValue::toFeeItemValue))
    }

    /**
     * 訂單來源在對照檔的形式，欄位意義見 [OrderSourceInfo]
     *
     * @property name 訂單來源名稱
     * @property fees 選擇這個來源時帶入的費用
     * @property acceptedPaymentMethods 這個來源接受的付款方式
     */
    @Serializable
    class OrderSource(
        private val name: String,
        private val fees: List<FeeValue>,
        private val acceptedPaymentMethods: List<AcceptedMethod>,
    ) {

        /**
         * 轉成公式使用的訂單來源
         *
         * @return 欄位相同的 [OrderSourceInfo]，費用與付款方式逐筆轉換
         */
        fun toOrderSourceInfo() = OrderSourceInfo(
            name = name,
            fees = fees.map(FeeValue::toFeeItemValue),
            acceptedPaymentMethods = acceptedPaymentMethods.map(AcceptedMethod::toAcceptedPaymentMethod),
        )
    }

    /**
     * 動作之後的費用清單與付款方式，以及來源接受的付款方式與還能加入的費用名稱
     *
     * @property acceptedPaymentMethodNames 來源接受的付款方式名稱，依名稱排序；來源不在主檔時是空清單
     * @property addableFeeItemNames 還能加入的費用項目名稱，依名稱排序
     * @property entries 費用清單
     * @property paymentMethod 付款方式名稱；選擇訂單來源後不被接受時為空字串
     */
    @Serializable
    class Expected(
        private val acceptedPaymentMethodNames: List<String>,
        private val addableFeeItemNames: List<String>,
        private val entries: List<ParityFeeEntry>,
        private val paymentMethod: String,
    )
}
