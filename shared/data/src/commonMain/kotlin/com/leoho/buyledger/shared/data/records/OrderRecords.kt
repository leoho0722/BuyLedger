package com.leoho.buyledger.shared.data.records

import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.LedgerCustomer
import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.LedgerOrderItem
import com.leoho.buyledger.shared.coremodel.OrderFeeEntry
import com.leoho.buyledger.shared.coremodel.PhotoRef
import com.leoho.buyledger.shared.data.schema.LedgerDatabase
import com.leoho.buyledger.shared.data.schema.OrderCampaign
import com.leoho.buyledger.shared.data.schema.OrderCategory
import com.leoho.buyledger.shared.data.schema.OrderItem
import com.leoho.buyledger.shared.data.schema.OrderMergedSource
import com.leoho.buyledger.shared.data.schema.OrderPhoto
import kotlin.time.Instant
import com.leoho.buyledger.shared.data.schema.LedgerOrder as OrderRow
import com.leoho.buyledger.shared.data.schema.OrderFeeEntry as FeeEntryRow

/** 訂單與它的清單在資料庫的讀寫；只在 [com.leoho.buyledger.shared.data.DatabaseHandle] 的一次操作內使用 */
internal class OrderRecords(database: LedgerDatabase) {

    private val queries = database.ledgerOrderQueries

    /** 全部訂單，依日期由新到舊，日期相同時依編號；不含照片 */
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

    /** 一筆訂單的照片，依原本的順序 */
    fun fetchPhotos(orderId: String): List<PhotoRef> =
        queries.selectPhotosOf(orderId).executeAsList().map { PhotoRef(it.sha256, it.byteCount) }

    /** 全部訂單的照片，以訂單編號分組；沒有照片的訂單不在裡面 */
    fun fetchAllPhotos(): Map<String, List<PhotoRef>> = queries.selectPhotos().executeAsList()
        .groupBy({ it.orderId }, { PhotoRef(it.sha256, it.byteCount) })

    /** 寫入新的訂單，包含照片 */
    fun insert(order: LedgerOrder) {
        queries.insertOrder(makeRow(order))
        insertDetails(order)
        order.photos.forEachIndexed { index, photo ->
            queries.insertPhoto(OrderPhoto(order.id, index.toLong(), photo.sha256, photo.byteCount))
        }
    }

    /** 刪除訂單與它的清單 */
    fun delete(orderId: String) {
        queries.deleteOrder(orderId)
    }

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
                    calculation = entry.calculation.rawValue,
                    rateBase = entry.rateBase.rawValue,
                    rounding = entry.rounding.rawValue,
                    value_ = feeEntryValues.storedDecimal("value", entry.value),
                    origin = entry.origin.rawValue,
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

    private fun makeRow(order: LedgerOrder): OrderRow {
        val values = RecordValues("LedgerOrder", order.id)
        return OrderRow(
            id = order.id,
            customerName = order.customer.name,
            customerInitials = order.customer.initials,
            customerTier = order.customer.tier.rawValue,
            status = order.status.rawValue,
            currency = order.currency.rawValue,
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
            paymentReceiptStatus = order.paymentReceiptStatus.rawValue,
        )
    }

    private fun makeOrder(row: OrderRow, details: Details): LedgerOrder {
        val values = RecordValues("LedgerOrder", row.id)
        return LedgerOrder(
            id = row.id,
            customer = LedgerCustomer(
                name = row.customerName,
                initials = row.customerInitials,
                tier = values.rawValue("customerTier", row.customerTier),
            ),
            status = values.rawValue("status", row.status),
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
            paymentReceiptStatus = values.rawValue("paymentReceiptStatus", row.paymentReceiptStatus),
            photos = emptyList(),
            mergedSourceIds = details.mergedSources[row.id].orEmpty().map { it.sourceOrderId },
            feeEntries = details.feeEntries[row.id].orEmpty().map(::makeFeeEntry),
        )
    }

    private fun makeItem(row: OrderItem): LedgerOrderItem {
        val values = RecordValues("OrderItem", row.orderId)
        return LedgerOrderItem(
            id = row.id,
            name = row.name,
            quantity = values.int("quantity", row.quantity),
            unitPrice = values.decimal("unitPrice", row.unitPrice),
        )
    }

    private fun makeFeeEntry(row: FeeEntryRow): OrderFeeEntry {
        val values = RecordValues("OrderFeeEntry", row.orderId)
        return OrderFeeEntry(
            name = row.name,
            calculation = values.rawValue("calculation", row.calculation),
            rateBase = values.rawValue("rateBase", row.rateBase),
            rounding = values.rawValue("rounding", row.rounding),
            value = values.decimal("value", row.value_),
            origin = values.rawValue("origin", row.origin),
        )
    }

    /** 訂單的各種清單，以訂單編號分組 */
    private class Details(
        val items: Map<String, List<OrderItem>>,
        val feeEntries: Map<String, List<FeeEntryRow>>,
        val categories: Map<String, List<OrderCategory>>,
        val campaigns: Map<String, List<OrderCampaign>>,
        val mergedSources: Map<String, List<OrderMergedSource>>,
    )
}
