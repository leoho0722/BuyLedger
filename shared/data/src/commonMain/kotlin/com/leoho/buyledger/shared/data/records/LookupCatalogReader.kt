package com.leoho.buyledger.shared.data.records

import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.LookupNameOrdering
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.LookupCatalogKind

/** 讀出主檔並依名稱排序；只在 [com.leoho.buyledger.shared.data.DatabaseHandle] 的一次操作內使用 */
internal class LookupCatalogReader(private val records: LookupRecords, collator: NameCollator) {

    private val ordering = LookupNameOrdering(collator)

    /** 全部主檔；任何一種讀不出來時失敗 */
    fun readAll(): LookupCatalog =
        LookupCatalogKind.entries.fold(LookupCatalog()) { catalog, kind -> read(kind, catalog) }

    /** 以讀出的內容取代 [catalog] 的 [kind] */
    fun read(kind: LookupCatalogKind, catalog: LookupCatalog): LookupCatalog = when (kind) {
        LookupCatalogKind.ORDER_SOURCE -> catalog.copy(
            orderSourceInfos = records.fetchOrderSources().sortedWith(compareBy(ordering) { it.name }),
        )
        LookupCatalogKind.CATEGORY -> catalog.copy(categories = records.fetchCategories().sortedWith(ordering))
        LookupCatalogKind.PAYMENT_METHOD -> catalog.copy(
            paymentMethods = records.fetchPaymentMethods().sortedWith(compareBy(ordering) { it.name }),
        )
        LookupCatalogKind.RECONCILIATION_STATUS -> catalog.copy(
            reconciliationStatuses = records.fetchReconciliationStatuses().sortedWith(ordering),
        )
        LookupCatalogKind.FEE_ITEM -> catalog.copy(
            feeItems = records.fetchFeeItems().sortedWith(compareBy(ordering) { it.name }),
        )
    }
}
