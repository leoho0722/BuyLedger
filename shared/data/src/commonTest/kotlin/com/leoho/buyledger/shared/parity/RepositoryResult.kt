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
import com.leoho.buyledger.shared.data.LookupRenameOutcome
import com.leoho.buyledger.shared.data.OrderCreationOutcome
import com.leoho.buyledger.shared.data.OrderMergeOutcome
import com.leoho.buyledger.shared.data.OrderSourceWriteOutcome
import com.leoho.buyledger.shared.data.OrderUpdateOutcome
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

    /** 操作成功完成，沒有其他的回傳內容 */
    @Serializable
    @SerialName("completed")
    data object Completed : RepositoryResult

    /**
     * 讀取全部訂單的結果
     *
     * @property lines 每筆訂單的資料集行，依 `fetchOrders` 的順序
     */
    @Serializable
    @SerialName("orders")
    class Orders(val lines: List<String>) : RepositoryResult

    /**
     * 讀取訂單照片的結果
     *
     * @property sha256 照片檔內容重新計算的 SHA-256，依照片的順序
     */
    @Serializable
    @SerialName("photos")
    class Photos(val sha256: List<String>) : RepositoryResult

    /**
     * 新增或合併訂單時，訂單編號已被使用
     *
     * @property id 已被使用的訂單編號
     */
    @Serializable
    @SerialName("identifierCollision")
    class IdentifierCollision(val id: String) : RepositoryResult

    /**
     * 讀取全部開團的結果
     *
     * @property lines 每個開團的資料集行，依 `fetchCampaigns` 的順序
     */
    @Serializable
    @SerialName("campaigns")
    class Campaigns(val lines: List<String>) : RepositoryResult

    /**
     * 刪除開團的結果
     *
     * @property eventIdentifiers 要從行事曆刪除的事件識別碼，沒有提醒時是空清單
     */
    @Serializable
    @SerialName("campaignRemoved")
    class CampaignRemoved(val eventIdentifiers: List<String>) : RepositoryResult

    /**
     * 讀取全部提醒的結果
     *
     * @property lines 每個開團一筆提醒的資料集行，依開團編號的碼位排序
     */
    @Serializable
    @SerialName("reminderLinks")
    class ReminderLinks(val lines: List<String>) : RepositoryResult

    /**
     * 使用某個付款方式的訂單數
     *
     * @property value 訂單數
     */
    @Serializable
    @SerialName("count")
    class Count(val value: Int) : RepositoryResult

    /**
     * 讀取主檔的結果，或寫入主檔但不列出改寫訂單的結果
     *
     * @property content 讀出或寫入後的主檔
     */
    @Serializable
    @SerialName("catalog")
    class CatalogRead(val content: Catalog) : RepositoryResult

    /** 沒有寫入主檔，例如改名時新名稱是空白或沒有改變 */
    @Serializable
    @SerialName("unchanged")
    data object Unchanged : RepositoryResult

    /**
     * 更新付款方式，或新增、更新費用項目的結果
     *
     * @property content 寫入後的主檔
     * @property affectedOrders 被改寫的訂單的資料集行，依訂單編號的碼位排序；沒有改寫訂單時是空清單
     */
    @Serializable
    @SerialName("catalogAndOrders")
    class CatalogAndOrders(val content: Catalog, val affectedOrders: List<String>) : RepositoryResult

    /**
     * 寫入被業務規則拒絕，沒有寫入任何資料
     *
     * @property reason 拒絕的原因
     * @property names 相關的名稱，例如重複的費用項目名稱，沒有時是空清單
     */
    @Serializable
    @SerialName("rejected")
    class Rejected(val reason: Reason, val names: List<String>) : RepositoryResult

    /**
     * [LookupCatalog] 的對照檔格式，各清單的順序與它相同
     *
     * @property categories 商品類別的名稱
     * @property paymentMethods 付款方式的資料集行
     * @property orderSources 訂單來源的資料集行
     * @property reconciliationStatuses 對帳狀態的名稱
     * @property feeItems 費用項目的資料集行
     */
    @Serializable
    class Catalog(
        private val categories: List<String>,
        private val paymentMethods: List<String>,
        private val orderSources: List<String>,
        private val reconciliationStatuses: List<String>,
        private val feeItems: List<String>,
    ) {

        /**
         * 把讀出的主檔轉成對照檔的格式
         *
         * @param catalog 要轉換的主檔
         */
        constructor(catalog: LookupCatalog) : this(
            categories = catalog.categories,
            paymentMethods = catalog.paymentMethods.map { it.datasetLine() },
            orderSources = catalog.orderSourceInfos.map { it.datasetLine() },
            reconciliationStatuses = catalog.reconciliationStatuses,
            feeItems = catalog.feeItems.map { it.datasetLine() },
        )
    }

    /** 寫入被拒絕的原因，序列化成 `@SerialName` 的字串 */
    @Serializable
    enum class Reason {
        /** 名稱去掉頭尾空白後是空的 */
        @SerialName("emptyName")
        EMPTY_NAME,

        /** 名稱已被另一個項目使用；新增費用項目時一律拒絕，編輯費用項目或訂單來源時只有撞名選擇拒絕才拒絕 */
        @SerialName("nameAlreadyUsed")
        NAME_ALREADY_USED,

        /** 修改或合併會改變被訂單來源引用的計算方式 */
        @SerialName("calculationLocked")
        CALCULATION_LOCKED,

        /** 比例不在 0 到 1 之間 */
        @SerialName("rateOutOfRange")
        RATE_OUT_OF_RANGE,

        /** 固定金額是負數 */
        @SerialName("negativeFixedAmount")
        NEGATIVE_FIXED_AMOUNT,

        /** 同一個費用項目同時設在訂單來源與接受的付款方式上 */
        @SerialName("feeItemOnSourceAndPaymentMethod")
        FEE_ITEM_ON_SOURCE_AND_PAYMENT_METHOD,

        /** 同一個費用項目在同一個費用清單中出現多次 */
        @SerialName("duplicateFeeItem")
        DUPLICATE_FEE_ITEM,

        /** 同一個付款方式在接受清單中出現多次 */
        @SerialName("duplicateAcceptedPaymentMethod")
        DUPLICATE_ACCEPTED_PAYMENT_METHOD,

        /** 引用了費用項目主檔沒有的費用項目 */
        @SerialName("unknownFeeItem")
        UNKNOWN_FEE_ITEM,

        /** 引用了付款方式主檔沒有的付款方式 */
        @SerialName("unknownPaymentMethod")
        UNKNOWN_PAYMENT_METHOD,

        /** 數值超出費用計算方式允許的範圍 */
        @SerialName("invalidValue")
        INVALID_VALUE,
    }
}

/** [RepositoryResult] 的序列化器，JSON 採用 Swift 列舉的 `{"名稱": {參數}}` 格式 */
internal object RepositoryResultSerializer : SwiftEnumSerializer<RepositoryResult>(RepositoryResult.serializer())

/**
 * 新增訂單的結果轉成對照檔的結果
 *
 * @return 建立成功是 [RepositoryResult.Completed]，編號衝突是 [RepositoryResult.IdentifierCollision]
 */
internal fun OrderCreationOutcome.toRepositoryResult(): RepositoryResult = when (this) {
    OrderCreationOutcome.Created -> RepositoryResult.Completed
    is OrderCreationOutcome.IdentifierCollision -> RepositoryResult.IdentifierCollision(orderId)
}

/**
 * 合併訂單的結果轉成對照檔的結果
 *
 * @return 合併成功是 [RepositoryResult.Completed]，編號衝突是 [RepositoryResult.IdentifierCollision]
 * @throws IllegalStateException 來源已經改過時；對照檔的操作都以目前的內容當基底，不會發生
 */
internal fun OrderMergeOutcome.toRepositoryResult(): RepositoryResult = when (this) {
    OrderMergeOutcome.Created -> RepositoryResult.Completed
    is OrderMergeOutcome.IdentifierCollision -> RepositoryResult.IdentifierCollision(orderId)
    is OrderMergeOutcome.SourcesChanged -> error("來源訂單和目前保存的內容不同：$current")
}

/**
 * 更新狀態的結果轉成對照檔的結果
 *
 * @return [RepositoryResult.Orders]，內容是更新後的訂單
 * @throws IllegalStateException 有訂單已經被合併時；對照檔的操作都以目前的狀態更新，不會發生
 */
internal fun OrderUpdateOutcome.toRepositoryResult(): RepositoryResult = when (this) {
    is OrderUpdateOutcome.Updated -> RepositoryResult.Orders(orders.map { it.datasetLine() })
    is OrderUpdateOutcome.Conflict -> error("訂單的狀態和目前保存的狀態不同：$current")
}

/**
 * 讀出或寫入後的主檔轉成對照檔的結果
 *
 * @return [RepositoryResult.CatalogRead]，內容是這份主檔
 */
internal fun LookupCatalog.toRepositoryResult() = RepositoryResult.CatalogRead(RepositoryResult.Catalog(this))

/**
 * 只有名稱的主檔改名的結果轉成對照檔的結果
 *
 * @return [RepositoryResult.CatalogRead]，內容是寫入後的主檔
 * @throws IllegalStateException 原本的名稱不存在時；對照檔的操作都寫入存在的項目，不會發生
 */
internal fun LookupRenameOutcome.toRepositoryResult(): RepositoryResult = when (this) {
    is LookupRenameOutcome.Written -> catalog.toRepositoryResult()
    LookupRenameOutcome.Conflict -> error("要改名的主檔不存在")
}

/**
 * 付款方式編輯的結果轉成對照檔的結果
 *
 * @return [RepositoryResult.CatalogAndOrders]，內容是寫入後的主檔與受影響的訂單
 * @throws IllegalStateException 付款方式和基底不同時；對照檔的操作都以目前的內容當基底，不會發生
 */
internal fun PaymentMethodEditResult.toRepositoryResult(): RepositoryResult = when (this) {
    is PaymentMethodEditResult.Written -> catalogAndOrders(catalog, affectedOrders)
    is PaymentMethodEditResult.Conflict -> error("要編輯的付款方式不存在或和基底不同：$current")
}

/**
 * 費用項目寫入的結果轉成對照檔的結果
 *
 * @return 寫入成功是 [RepositoryResult.CatalogAndOrders]，被拒絕是 [RepositoryResult.Rejected]
 * @throws IllegalStateException 費用項目和基底不同時；對照檔的操作都以目前的內容當基底，不會發生
 */
internal fun FeeItemWriteOutcome.toRepositoryResult(): RepositoryResult = when (this) {
    is FeeItemWriteOutcome.Conflict -> error("要更新的費用項目不存在或和基底不同：$current")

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

/**
 * 訂單來源寫入的結果轉成對照檔的結果
 *
 * @return 寫入成功是 [RepositoryResult.CatalogRead]，被拒絕是 [RepositoryResult.Rejected]
 * @throws IllegalStateException 訂單來源和基底不同時；對照檔的操作都以目前的內容當基底，不會發生
 */
internal fun OrderSourceWriteOutcome.toRepositoryResult(): RepositoryResult = when (this) {
    is OrderSourceWriteOutcome.Conflict -> error("要更新的訂單來源不存在或和基底不同：$current")

    is OrderSourceWriteOutcome.Written -> catalog.toRepositoryResult()

    is OrderSourceWriteOutcome.Rejected -> when (val rejection = rejection) {
        OrderSourceRejection.EmptyName -> rejected(RepositoryResult.Reason.EMPTY_NAME)
        OrderSourceRejection.NameAlreadyUsed -> rejected(RepositoryResult.Reason.NAME_ALREADY_USED)
        is OrderSourceRejection.InvalidConfiguration -> rejection.violation.toRepositoryResult()
    }
}

/**
 * 訂單來源設定的違規轉成被拒絕的結果
 *
 * @return [RepositoryResult.Rejected]，原因對應違規的種類
 */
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

/**
 * 把拒絕的原因與相關的名稱組成結果
 *
 * @param reason 拒絕的原因
 * @param names 相關的名稱，沒有時是空清單
 * @return [RepositoryResult.Rejected]
 */
private fun rejected(reason: RepositoryResult.Reason, vararg names: String) =
    RepositoryResult.Rejected(reason, names.toList())

/**
 * 介面沒有規定改寫後的訂單的順序，所以和對照檔一樣依編號排序
 *
 * @param catalog 寫入後的主檔
 * @param orders 被改寫的訂單
 * @return [RepositoryResult.CatalogAndOrders]，內容是主檔與改寫後的訂單
 */
private fun catalogAndOrders(catalog: LookupCatalog, orders: List<LedgerOrder>) = RepositoryResult.CatalogAndOrders(
    content = RepositoryResult.Catalog(catalog),
    affectedOrders = orders.sortedWith { a, b -> compareCodePoints(a.id, b.id) }.map { it.datasetLine() },
)

/**
 * 訂單在資料集中的那一行
 *
 * @return 資料集的這一行，沒有多餘空白的 JSON，不含換行
 */
internal fun LedgerOrder.datasetLine() = datasetLine(orders = listOf(this))

/**
 * 開團在資料集中的那一行
 *
 * @return 資料集的這一行，沒有多餘空白的 JSON，不含換行
 */
internal fun Campaign.datasetLine() = datasetLine(campaigns = listOf(this))

/**
 * 提醒在資料集中的那一行
 *
 * @return 資料集的這一行，沒有多餘空白的 JSON，不含換行
 */
internal fun CampaignReminderLink.datasetLine() = datasetLine(reminderLinks = listOf(this))

/**
 * 付款方式在資料集中的那一行
 *
 * @return 資料集的這一行，沒有多餘空白的 JSON，不含換行
 */
private fun PaymentMethodInfo.datasetLine() = datasetLine(paymentMethods = listOf(this))

/**
 * 訂單來源在資料集中的那一行
 *
 * @return 資料集的這一行，沒有多餘空白的 JSON，不含換行
 */
private fun OrderSourceInfo.datasetLine() = datasetLine(orderSources = listOf(this))

/**
 * 費用項目在資料集中的那一行
 *
 * @return 資料集的這一行，沒有多餘空白的 JSON，不含換行
 */
private fun FeeItemInfo.datasetLine() = datasetLine(feeItems = listOf(this))

/**
 * 一筆紀錄在資料集的那一行
 *
 * 一次只傳一筆，因為資料集會重新排序，看不出讀出的順序；只傳其中一個參數，其餘維持空清單
 *
 * @param paymentMethods 要轉換的付款方式
 * @param orderSources 要轉換的訂單來源
 * @param feeItems 要轉換的費用項目
 * @param campaigns 要轉換的開團
 * @param reminderLinks 要轉換的提醒
 * @param orders 要轉換的訂單
 * @return 資料集的這一行，沒有多餘空白的 JSON，不含換行
 */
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
