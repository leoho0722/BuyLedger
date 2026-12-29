package com.leoho.buyledger.shared.data.records

import app.cash.sqldelight.Query
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.LedgerCustomer
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LedgerOrderItem
import com.leoho.buyledger.shared.coremodel.OrderFeeEntry
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PhotoRef
import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.data.schema.LedgerDatabase
import com.leoho.buyledger.shared.data.schema.OrderCampaign
import com.leoho.buyledger.shared.data.schema.OrderCategory
import com.leoho.buyledger.shared.data.schema.OrderItem
import com.leoho.buyledger.shared.data.schema.OrderMergedSource
import com.leoho.buyledger.shared.data.schema.OrderPhoto
import com.leoho.buyledger.shared.domain.LookupKind
import kotlin.time.Instant
import com.leoho.buyledger.shared.data.schema.LedgerOrder as OrderRow
import com.leoho.buyledger.shared.data.schema.OrderFeeEntry as FeeEntryRow

/**
 * 訂單與它的清單在資料庫的讀寫；只在 [com.leoho.buyledger.shared.data.DatabaseHandle] 的一次操作內使用
 *
 * @param database 已開啟的資料庫
 */
internal class OrderRecords(database: LedgerDatabase) {

    /** 訂單各資料表的查詢 */
    private val queries = database.ledgerOrderQueries

    /**
     * 讀取全部訂單
     *
     * @return 訂單，依日期由新到舊，日期相同時依編號；不含照片
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 有讀不懂的欄位時
     */
    fun fetchAll(): List<LedgerOrder> {
        val details = Details(
            items = queries.selectItems().executeAsList().groupBy { it.orderId },
            feeEntries = queries.selectFeeEntries().executeAsList().groupBy { it.orderId },
            categories = queries.selectCategories().executeAsList().groupBy { it.orderId },
            campaigns = queries.selectCampaigns().executeAsList().groupBy { it.orderId },
            mergedSources = queries.selectMergedSources().executeAsList().groupBy { it.orderId },
        )
        return queries.selectOrders().executeAsList().map { makeOrder(it, details) }
    }

    /**
     * 檢查訂單是否存在
     *
     * @param orderId 訂單編號
     * @return 有這個編號的訂單時為 `true`
     */
    fun exists(orderId: String): Boolean = queries.selectOrder(orderId).executeAsOneOrNull() != null

    /**
     * 讀取一筆訂單
     *
     * @param orderId 訂單編號
     * @return 訂單，不含照片；沒有這個編號時為 `null`
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 有讀不懂的欄位時
     */
    fun find(orderId: String): LedgerOrder? {
        val row = queries.selectOrder(orderId).executeAsOneOrNull() ?: return null
        val details = Details(
            items = mapOf(orderId to queries.selectItemsOf(orderId).executeAsList()),
            feeEntries = mapOf(orderId to queries.selectFeeEntriesOf(orderId).executeAsList()),
            categories = mapOf(orderId to queries.selectCategoriesOf(orderId).executeAsList()),
            campaigns = mapOf(orderId to queries.selectCampaignsOf(orderId).executeAsList()),
            mergedSources = mapOf(orderId to queries.selectMergedSourcesOf(orderId).executeAsList()),
        )
        return makeOrder(row, details)
    }

    /**
     * 讀取一筆訂單的照片紀錄，不檢查照片檔
     *
     * @param orderId 訂單編號
     * @return 照片的雜湊與大小，依原本的順序；沒有這筆訂單時是空清單
     */
    fun fetchPhotos(orderId: String): List<PhotoRef> =
        queries.selectPhotosOf(orderId).executeAsList().map { PhotoRef(it.sha256, it.byteCount) }

    /**
     * 讀取全部訂單的照片紀錄，不檢查照片檔
     *
     * @return 照片的雜湊與大小，以訂單編號分組，各組依原本的順序；沒有照片的訂單不在裡面
     */
    fun fetchAllPhotos(): Map<String, List<PhotoRef>> = queries
        .selectPhotos()
        .executeAsList()
        .groupBy({ it.orderId }, { PhotoRef(it.sha256, it.byteCount) })

    /**
     * 寫入新的訂單，包含照片
     *
     * 照片只寫入雜湊與大小，不處理照片檔
     *
     * @param order 要寫入的訂單
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 金額、費率或比例超出能保存的範圍時
     */
    fun insert(order: LedgerOrder) {
        queries.insertOrder(makeRow(order))
        insertDetails(order)
        order.photos.forEachIndexed { index, photo ->
            queries.insertPhoto(OrderPhoto(order.id, index.toLong(), photo.sha256, photo.byteCount))
        }
    }

    /**
     * 更新既有的訂單，照片維持原樣；呼叫端先確認訂單存在
     *
     * @param order 更新後的訂單，依它的編號找到要更新的訂單；不使用它的 `photos`
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 金額、費率或比例超出能保存的範圍時
     */
    fun update(order: LedgerOrder) {
        val row = makeRow(order)
        queries.updateOrder(
            customerName = row.customerName,
            customerInitials = row.customerInitials,
            customerTier = row.customerTier,
            status = row.status,
            currency = row.currency,
            date = row.date,
            itemCost = row.itemCost,
            domesticShipping = row.domesticShipping,
            internationalShipping = row.internationalShipping,
            foreignDomesticShipping = row.foreignDomesticShipping,
            chargedAmount = row.chargedAmount,
            cardlessDeductionAmount = row.cardlessDeductionAmount,
            cardlessSupplementAmount = row.cardlessSupplementAmount,
            orderSource = row.orderSource,
            paymentMethod = row.paymentMethod,
            notes = row.notes,
            reconciliationStatus = row.reconciliationStatus,
            paymentReceiptStatus = row.paymentReceiptStatus,
            id = row.id,
        )
        queries.deleteDetails(order.id)
        insertDetails(order)
    }

    /**
     * 只更新狀態；沒有這個編號時不變更資料
     *
     * @param orderId 訂單編號
     * @param status 新的狀態
     */
    fun updateStatus(orderId: String, status: OrderStatus) {
        queries.updateOrderStatus(status = status.storedValue, id = orderId)
    }

    /**
     * 刪除訂單與它的清單
     *
     * @param orderId 訂單編號
     */
    fun delete(orderId: String) {
        queries.deleteOrder(orderId)
    }

    /**
     * 找出引用某個主檔名稱的訂單
     *
     * 同一個名稱的不同 Unicode 寫法視為相同，見 [nameKey]
     *
     * @param kind 主檔種類
     * @param name 主檔名稱
     * @return 訂單編號，依編號排序；同一筆訂單只列一次
     */
    fun idsReferencing(kind: LookupKind, name: String): List<String> = ids(
        name,
        when (kind) {
            LookupKind.ORDER_SOURCE -> queries.selectOrderSources(::NameReference)
            LookupKind.CATEGORY -> queries.selectCategories { orderId, _, category -> NameReference(orderId, category) }
            LookupKind.PAYMENT_METHOD -> queries.selectPaymentMethods(::NameReference)
            LookupKind.RECONCILIATION_STATUS -> queries.selectReconciliationStatuses(::NameReference)
        },
    )

    /**
     * 找出屬於某個開團的訂單
     *
     * @param name 開團名稱，以 [nameKey] 比對
     * @return 訂單編號，依編號排序；同一筆訂單只列一次
     */
    fun idsInCampaign(name: String): List<String> =
        ids(name, queries.selectCampaigns { orderId, _, campaign -> NameReference(orderId, campaign) })

    /**
     * 找出有某個名稱的費用的訂單
     *
     * @param name 費用名稱，以 [nameKey] 比對
     * @return 訂單編號，依編號排序；同一筆訂單只列一次
     */
    fun idsWithFee(name: String): List<String> =
        ids(name, queries.selectFeeEntries { orderId, _, fee, _, _, _, _, _ -> NameReference(orderId, fee) })

    /**
     * 逐筆改寫訂單並存回資料庫，照片維持原樣
     *
     * @param orderIds 要改寫的訂單編號，都要是既有的訂單
     * @param rewrite 由原本的訂單算出要存回的訂單
     * @return 改寫後的訂單，依 [orderIds] 的順序，不含照片
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 訂單有讀不懂的欄位，或改寫後的金額、費率或比例超出能保存的範圍時
     */
    fun rewrite(orderIds: List<String>, rewrite: (LedgerOrder) -> LedgerOrder): List<LedgerOrder> =
        orderIds.map { rewrite(checkNotNull(find(it))).also(::update) }

    /**
     * 從 [references] 找出引用 [name] 的訂單，名稱以 [nameKey] 比對
     *
     * @param name 要找的名稱
     * @param references 查出每筆訂單引用的名稱
     * @return 訂單編號，依 [references] 的順序；同一筆訂單只列一次
     */
    private fun ids(name: String, references: Query<NameReference>): List<String> {
        val key = nameKey(name)
        return references
            .executeAsList()
            .filter { nameKey(it.name) == key }
            .map { it.orderId }
            .distinct()
    }

    /**
     * 寫入訂單照片以外的清單
     *
     * @param order 清單所屬的訂單
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 商品單價或費用數值超出能保存的範圍時
     */
    private fun insertDetails(order: LedgerOrder) {
        val itemValues = RecordValues("OrderItem", order.id)
        order.items.forEachIndexed { index, item ->
            queries.insertItem(
                OrderItem(
                    orderId = order.id,
                    position = index.toLong(),
                    id = item.id,
                    name = item.name,
                    quantity = item.quantity.toLong(),
                    unitPrice = itemValues.storedDecimal("unitPrice", item.unitPrice),
                ),
            )
        }
        val feeEntryValues = RecordValues("OrderFeeEntry", order.id)
        order.feeEntries.forEachIndexed { index, entry ->
            queries.insertFeeEntry(
                FeeEntryRow(
                    orderId = order.id,
                    position = index.toLong(),
                    name = entry.name,
                    calculation = entry.calculation.storedValue,
                    rateBase = entry.rateBase.storedValue,
                    rounding = entry.rounding.storedValue,
                    value_ = feeEntryValues.storedDecimal("value", entry.value),
                    origin = entry.origin.storedValue,
                ),
            )
        }
        order.categories.forEachIndexed { index, name ->
            queries.insertCategory(OrderCategory(order.id, index.toLong(), name))
        }
        order.campaignNames.forEachIndexed { index, name ->
            queries.insertCampaign(OrderCampaign(order.id, index.toLong(), name))
        }
        order.mergedSourceIds.forEachIndexed { index, id ->
            queries.insertMergedSource(OrderMergedSource(order.id, index.toLong(), id))
        }
    }

    /**
     * 轉成訂單資料表的一列，不含各種清單
     *
     * @param order 要保存的訂單
     * @return 資料表的列
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 金額超出能保存的範圍時
     */
    private fun makeRow(order: LedgerOrder): OrderRow {
        val values = RecordValues("LedgerOrder", order.id)
        return OrderRow(
            id = order.id,
            customerName = order.customer.name,
            customerInitials = order.customer.initials,
            customerTier = order.customer.tier.storedValue,
            status = order.status.storedValue,
            currency = order.currency.storedValue,
            date = order.date.toEpochMilliseconds(),
            itemCost = values.storedDecimal("itemCost", order.itemCost),
            domesticShipping = values.storedDecimal("domesticShipping", order.domesticShipping),
            internationalShipping = values.storedDecimal("internationalShipping", order.internationalShipping),
            foreignDomesticShipping = values.storedDecimal("foreignDomesticShipping", order.foreignDomesticShipping),
            chargedAmount = values.storedDecimal("chargedAmount", order.chargedAmount),
            cardlessDeductionAmount = values.storedDecimal("cardlessDeductionAmount", order.cardlessDeductionAmount),
            cardlessSupplementAmount = values.storedDecimal("cardlessSupplementAmount", order.cardlessSupplementAmount),
            orderSource = order.orderSource,
            paymentMethod = order.paymentMethod,
            notes = order.notes,
            reconciliationStatus = order.reconciliationStatus,
            paymentReceiptStatus = order.paymentReceiptStatus.storedValue,
        )
    }

    /**
     * 以訂單資料表的一列與清單組成訂單
     *
     * @param row 訂單資料表的列
     * @param details 以訂單編號分組的清單，只取 [row] 這筆訂單的部分
     * @return 訂單，`photos` 是空清單
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 有讀不懂的欄位時
     */
    private fun makeOrder(row: OrderRow, details: Details): LedgerOrder {
        val values = RecordValues("LedgerOrder", row.id)
        return LedgerOrder(
            id = row.id,
            customer = LedgerCustomer(
                name = row.customerName,
                initials = row.customerInitials,
                tier = values.storedValue("customerTier", row.customerTier),
            ),
            status = values.storedValue("status", row.status),
            currency = CurrencyCode(row.currency),
            date = Instant.fromEpochMilliseconds(row.date),
            items = details.items[row.id].orEmpty().map(::makeItem),
            itemCost = values.decimal("itemCost", row.itemCost),
            domesticShipping = values.decimal("domesticShipping", row.domesticShipping),
            internationalShipping = values.decimal("internationalShipping", row.internationalShipping),
            foreignDomesticShipping = values.decimal("foreignDomesticShipping", row.foreignDomesticShipping),
            chargedAmount = values.decimal("chargedAmount", row.chargedAmount),
            cardlessDeductionAmount = values.decimal("cardlessDeductionAmount", row.cardlessDeductionAmount),
            cardlessSupplementAmount = values.decimal("cardlessSupplementAmount", row.cardlessSupplementAmount),
            orderSource = row.orderSource,
            categories = details.categories[row.id].orEmpty().map { it.categoryName },
            paymentMethod = row.paymentMethod,
            notes = row.notes,
            reconciliationStatus = row.reconciliationStatus,
            campaignNames = details.campaigns[row.id].orEmpty().map { it.campaignName },
            paymentReceiptStatus = values.storedValue("paymentReceiptStatus", row.paymentReceiptStatus),
            photos = emptyList(),
            mergedSourceIds = details.mergedSources[row.id].orEmpty().map { it.sourceOrderId },
            feeEntries = details.feeEntries[row.id].orEmpty().map(::makeFeeEntry),
        )
    }

    /**
     * 轉成商品項目
     *
     * @param row 商品項目資料表的列
     * @return 商品項目
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 數量超出 32 位元的範圍，或單價讀不懂時
     */
    private fun makeItem(row: OrderItem): LedgerOrderItem {
        val values = RecordValues("OrderItem", row.orderId)
        return LedgerOrderItem(
            id = row.id,
            name = row.name,
            quantity = values.int("quantity", row.quantity),
            unitPrice = values.decimal("unitPrice", row.unitPrice),
        )
    }

    /**
     * 轉成訂單上的一筆費用
     *
     * @param row 費用資料表的列
     * @return 費用
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 有讀不懂的欄位時
     */
    private fun makeFeeEntry(row: FeeEntryRow): OrderFeeEntry {
        val values = RecordValues("OrderFeeEntry", row.orderId)
        return OrderFeeEntry(
            name = row.name,
            calculation = values.storedValue("calculation", row.calculation),
            rateBase = values.storedValue("rateBase", row.rateBase),
            rounding = values.storedValue("rounding", row.rounding),
            value = values.decimal("value", row.value_),
            origin = values.storedValue("origin", row.origin),
        )
    }

    /**
     * 訂單引用的一個名稱
     *
     * @property orderId 訂單編號
     * @property name 引用的名稱
     */
    private class NameReference(val orderId: String, val name: String)

    /**
     * 訂單的各種清單，以訂單編號分組
     *
     * @property items 商品項目
     * @property feeEntries 費用
     * @property categories 商品類別
     * @property campaigns 所屬的開團
     * @property mergedSources 合併來源的訂單
     */
    private class Details(
        val items: Map<String, List<OrderItem>>,
        val feeEntries: Map<String, List<FeeEntryRow>>,
        val categories: Map<String, List<OrderCategory>>,
        val campaigns: Map<String, List<OrderCampaign>>,
        val mergedSources: Map<String, List<OrderMergedSource>>,
    )
}
