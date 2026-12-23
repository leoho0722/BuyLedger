package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.coremodel.PaymentMethodInfo
import com.leoho.buyledger.shared.coremodel.compareCodePoints
import com.leoho.buyledger.shared.data.FeeItemWriteOutcome
import com.leoho.buyledger.shared.data.OrderCreationOutcome
import com.leoho.buyledger.shared.data.OrderSourceWriteOutcome
import com.leoho.buyledger.shared.data.PaymentMethodEditResult
import com.leoho.buyledger.shared.data.checksum.LedgerDataset
import com.leoho.buyledger.shared.data.checksum.lines
import com.leoho.buyledger.shared.domain.FeeItemRejection
import com.leoho.buyledger.shared.domain.FeeItemViolation
import com.leoho.buyledger.shared.domain.OrderSourceConfigurationViolation
import com.leoho.buyledger.shared.domain.OrderSourceRejection
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

/** 情境對照檔的一個操作結果，和 Swift 的 `RepositoryResult` 相同；紀錄以資料集的一行表示 */
@Serializable
internal sealed interface RepositoryResult {

    @Serializable
    @SerialName("completed")
    data object Completed : RepositoryResult

    @Serializable
    @SerialName("orders")
    class Orders(val lines: List<String>) : RepositoryResult

    @Serializable
    @SerialName("photos")
    class Photos(val sha256: List<String>) : RepositoryResult

    @Serializable
    @SerialName("identifierCollision")
    class IdentifierCollision(val id: String) : RepositoryResult

    @Serializable
    @SerialName("campaigns")
    class Campaigns(val lines: List<String>) : RepositoryResult

    @Serializable
    @SerialName("campaignRemoved")
    class CampaignRemoved(val eventIdentifiers: List<String>) : RepositoryResult

    @Serializable
    @SerialName("reminderLinks")
    class ReminderLinks(val lines: List<String>) : RepositoryResult

    @Serializable
    @SerialName("count")
    class Count(val value: Int) : RepositoryResult

    @Serializable
    @SerialName("catalog")
    class CatalogRead(val content: Catalog) : RepositoryResult

    @Serializable
    @SerialName("unchanged")
    data object Unchanged : RepositoryResult

    @Serializable
    @SerialName("catalogAndOrders")
    class CatalogAndOrders(val content: Catalog, val affectedOrders: List<String>) : RepositoryResult

    @Serializable
    @SerialName("rejected")
    class Rejected(val reason: Reason, val names: List<String>) : RepositoryResult

    @Serializable
    class Catalog(
        private val categories: List<String>,
        private val paymentMethods: List<String>,
        private val orderSources: List<String>,
        private val reconciliationStatuses: List<String>,
        private val feeItems: List<String>,
    ) {

        constructor(catalog: LookupCatalog) : this(
            categories = catalog.categories,
            paymentMethods = catalog.paymentMethods.map { it.datasetLine() },
            orderSources = catalog.orderSourceInfos.map { it.datasetLine() },
            reconciliationStatuses = catalog.reconciliationStatuses,
            feeItems = catalog.feeItems.map { it.datasetLine() },
        )
    }

    @Serializable
    enum class Reason {
        @SerialName("emptyName")
        EMPTY_NAME,

        @SerialName("nameAlreadyUsed")
        NAME_ALREADY_USED,

        @SerialName("calculationLocked")
        CALCULATION_LOCKED,

        @SerialName("rateOutOfRange")
        RATE_OUT_OF_RANGE,

        @SerialName("negativeFixedAmount")
        NEGATIVE_FIXED_AMOUNT,

        @SerialName("feeItemOnSourceAndPaymentMethod")
        FEE_ITEM_ON_SOURCE_AND_PAYMENT_METHOD,

        @SerialName("duplicateFeeItem")
        DUPLICATE_FEE_ITEM,

        @SerialName("duplicateAcceptedPaymentMethod")
        DUPLICATE_ACCEPTED_PAYMENT_METHOD,

        @SerialName("unknownFeeItem")
        UNKNOWN_FEE_ITEM,

        @SerialName("unknownPaymentMethod")
        UNKNOWN_PAYMENT_METHOD,

        @SerialName("invalidValue")
        INVALID_VALUE,
    }
}

internal object RepositoryResultSerializer : SwiftEnumSerializer<RepositoryResult>(RepositoryResult.serializer())

internal fun OrderCreationOutcome.toRepositoryResult(): RepositoryResult = when (this) {
    OrderCreationOutcome.Created -> RepositoryResult.Completed
    is OrderCreationOutcome.IdentifierCollision -> RepositoryResult.IdentifierCollision(orderId)
}

internal fun LookupCatalog.toRepositoryResult() = RepositoryResult.CatalogRead(RepositoryResult.Catalog(this))

internal fun PaymentMethodEditResult.toRepositoryResult() = catalogAndOrders(catalog, affectedOrders)

internal fun FeeItemWriteOutcome.toRepositoryResult(): RepositoryResult = when (this) {
    is FeeItemWriteOutcome.Written -> catalogAndOrders(catalog, affectedOrders)
    is FeeItemWriteOutcome.Rejected -> when (val rejection = rejection) {
        FeeItemRejection.NameAlreadyUsed -> rejected(RepositoryResult.Reason.NAME_ALREADY_USED)
        is FeeItemRejection.CalculationLocked -> RepositoryResult.Rejected(
            RepositoryResult.Reason.CALCULATION_LOCKED,
            rejection.referencingOrderSources,
        )
        is FeeItemRejection.InvalidValue -> rejected(
            when (rejection.violation) {
                FeeItemViolation.EMPTY_NAME -> RepositoryResult.Reason.EMPTY_NAME
                FeeItemViolation.RATE_OUT_OF_RANGE -> RepositoryResult.Reason.RATE_OUT_OF_RANGE
                FeeItemViolation.NEGATIVE_FIXED_AMOUNT -> RepositoryResult.Reason.NEGATIVE_FIXED_AMOUNT
            },
        )
    }
}

internal fun OrderSourceWriteOutcome.toRepositoryResult(): RepositoryResult = when (this) {
    is OrderSourceWriteOutcome.Written -> catalog.toRepositoryResult()
    is OrderSourceWriteOutcome.Rejected -> when (val rejection = rejection) {
        OrderSourceRejection.EmptyName -> rejected(RepositoryResult.Reason.EMPTY_NAME)
        OrderSourceRejection.NameAlreadyUsed -> rejected(RepositoryResult.Reason.NAME_ALREADY_USED)
        is OrderSourceRejection.InvalidConfiguration -> rejection.violation.toRepositoryResult()
    }
}

private fun OrderSourceConfigurationViolation.toRepositoryResult(): RepositoryResult = when (this) {
    is OrderSourceConfigurationViolation.FeeItemOnSourceAndPaymentMethod ->
        rejected(RepositoryResult.Reason.FEE_ITEM_ON_SOURCE_AND_PAYMENT_METHOD, feeItemName)
    is OrderSourceConfigurationViolation.DuplicateFeeItem ->
        rejected(RepositoryResult.Reason.DUPLICATE_FEE_ITEM, feeItemName)
    is OrderSourceConfigurationViolation.DuplicateAcceptedPaymentMethod ->
        rejected(RepositoryResult.Reason.DUPLICATE_ACCEPTED_PAYMENT_METHOD, paymentMethodName)
    is OrderSourceConfigurationViolation.UnknownFeeItem ->
        rejected(RepositoryResult.Reason.UNKNOWN_FEE_ITEM, feeItemName)
    is OrderSourceConfigurationViolation.UnknownPaymentMethod ->
        rejected(RepositoryResult.Reason.UNKNOWN_PAYMENT_METHOD, paymentMethodName)
    is OrderSourceConfigurationViolation.InvalidValue ->
        rejected(RepositoryResult.Reason.INVALID_VALUE, feeItemName)
}

private fun rejected(reason: RepositoryResult.Reason, vararg names: String) =
    RepositoryResult.Rejected(reason, names.toList())

/** 介面沒有規定改寫後的訂單的順序，所以和對照檔一樣依編號排序 */
private fun catalogAndOrders(catalog: LookupCatalog, orders: List<LedgerOrder>) = RepositoryResult.CatalogAndOrders(
    content = RepositoryResult.Catalog(catalog),
    affectedOrders = orders.sortedWith { a, b -> compareCodePoints(a.id, b.id) }.map { it.datasetLine() },
)

internal fun LedgerOrder.datasetLine() = datasetLine(orders = listOf(this))

internal fun Campaign.datasetLine() = datasetLine(campaigns = listOf(this))

internal fun CampaignReminderLink.datasetLine() = datasetLine(reminderLinks = listOf(this))

private fun PaymentMethodInfo.datasetLine() = datasetLine(paymentMethods = listOf(this))

private fun OrderSourceInfo.datasetLine() = datasetLine(orderSources = listOf(this))

private fun FeeItemInfo.datasetLine() = datasetLine(feeItems = listOf(this))

/** 一筆紀錄在資料集的那一行；一次只傳一筆，因為資料集會重新排序，看不出讀出的順序 */
private fun datasetLine(
    paymentMethods: List<PaymentMethodInfo> = emptyList(),
    orderSources: List<OrderSourceInfo> = emptyList(),
    feeItems: List<FeeItemInfo> = emptyList(),
    campaigns: List<Campaign> = emptyList(),
    reminderLinks: List<CampaignReminderLink> = emptyList(),
    orders: List<LedgerOrder> = emptyList(),
): String = LedgerDataset(
    categories = emptyList(),
    paymentMethods = paymentMethods,
    orderSources = orderSources,
    reconciliationStatuses = emptyList(),
    feeItems = feeItems,
    campaigns = campaigns,
    reminderLinks = reminderLinks,
    orders = orders,
).lines().single().text
