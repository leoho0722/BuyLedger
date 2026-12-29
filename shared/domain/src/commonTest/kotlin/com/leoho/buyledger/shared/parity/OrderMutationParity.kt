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
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseSerializers
import kotlin.time.Instant

// spectra-scenario: financial-formula-parity / Merging two proportional fee entries
// spectra-scenario: financial-formula-parity / Merging two orders with the same rate
// spectra-scenario: financial-formula-parity / A weighted rate that rounding twice would change
/** 合併訂單、套用付款方式分類，以及主檔改名與刪除時的訂單變換 */
internal object OrderMutationParity :
    ParitySubject<OrderMutationParity.Input, OrderMutationParity.Expected>(
        Input.serializer(),
        Expected.serializer(),
    ) {

    /**
     * 依 [Input.action] 變換訂單
     *
     * @param input 案例的輸入
     * @return 變換之後的訂單，欄位見 [Expected]
     * @throws IllegalArgumentException 動作需要的欄位是 `null` 時，例如合併缺少副訂單，或改名缺少名稱
     */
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

    /**
     * 訂單變換的輸入，各動作只取用需要的欄位
     *
     * @property action 要做的變換
     * @property order 要變換的訂單
     * @property secondaryOrder 要併入的副訂單，只有合併時使用
     * @property nowEpochMillis 合併後訂單的日期，Unix 紀元起算的毫秒數，只有合併時使用
     * @property cardlessPaymentMethods 無卡付款的付款方式名稱，合併時用來判斷付款方式與對帳狀態沿用哪一張訂單
     * @property rebuild 要覆寫的欄位，只有重建時使用
     * @property paymentMethodFlags 付款方式的分類，只有套用分類時使用
     * @property name 要移除的開團名稱，或要設定的訂單來源、付款方式與對帳狀態名稱
     * @property oldName 改名前的開團、類別或費用項目名稱
     * @property newName 改名後的開團、類別或費用項目名稱
     */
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

        /**
         * 必填的 [name]
         *
         * @throws IllegalArgumentException [name] 是 `null` 時
         */
        val requiredName: String
            get() = requireNotNull(name)

        /**
         * 必填的 [oldName]
         *
         * @throws IllegalArgumentException [oldName] 是 `null` 時
         */
        val requiredOldName: String
            get() = requireNotNull(oldName)

        /**
         * 必填的 [newName]
         *
         * @throws IllegalArgumentException [newName] 是 `null` 時
         */
        val requiredNewName: String
            get() = requireNotNull(newName)
    }

    /** 訂單變換的種類 */
    @Serializable
    enum class Action {

        /** 依付款方式的分類整理付款欄位 */
        @SerialName("applyPaymentMethodFlags")
        APPLY_PAYMENT_METHOD_FLAGS,

        /** 併入副訂單，金額相加 */
        @SerialName("merge")
        MERGE,

        /** 以 [Rebuild] 覆寫指定的欄位 */
        @SerialName("rebuild")
        REBUILD,

        /** 移除開團 */
        @SerialName("removeCampaign")
        REMOVE_CAMPAIGN,

        /** 開團改名，已有新名稱時不去除重複 */
        @SerialName("renameCampaign")
        RENAME_CAMPAIGN,

        /** 類別改名，已有新名稱時不去除重複 */
        @SerialName("renameCategory")
        RENAME_CATEGORY,

        /** 費用項目改名，已有新名稱的費用時併入那一筆 */
        @SerialName("renameFeeItem")
        RENAME_FEE_ITEM,

        /** 把訂單來源設為 `name` */
        @SerialName("renameOrderSource")
        RENAME_ORDER_SOURCE,

        /** 把付款方式設為 `name` */
        @SerialName("renamePaymentMethod")
        RENAME_PAYMENT_METHOD,

        /** 把對帳狀態設為 `name` */
        @SerialName("renameReconciliationStatus")
        RENAME_RECONCILIATION_STATUS,
    }

    /**
     * 要覆寫的欄位，`null` 的欄位沿用原訂單
     *
     * @property id 覆寫的訂單編號
     * @property status 覆寫的訂單狀態
     * @property chargedAmount 覆寫的收款金額
     * @property paymentReceiptStatus 覆寫的收款進度
     */
    @Serializable
    class Rebuild(
        private val id: String?,
        private val status: OrderStatus?,
        private val chargedAmount: BigDecimal?,
        private val paymentReceiptStatus: PaymentReceiptStatus?,
    ) {

        /**
         * 覆寫不是 `null` 的欄位，其餘沿用訂單原值
         *
         * @param order 要覆寫的訂單
         * @return 覆寫後的訂單
         */
        fun applyTo(order: LedgerOrder) = order.copy(
            id = id ?: order.id,
            status = status ?: order.status,
            chargedAmount = chargedAmount ?: order.chargedAmount,
            paymentReceiptStatus = paymentReceiptStatus ?: order.paymentReceiptStatus,
        )
    }

    /**
     * 變換之後的計算結果
     *
     * @property order 變換之後的訂單
     */
    @Serializable
    class Expected(private val order: ParityOrder)
}
