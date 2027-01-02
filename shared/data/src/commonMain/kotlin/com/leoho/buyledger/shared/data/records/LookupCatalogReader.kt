package com.leoho.buyledger.shared.data.records

import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.LookupNameOrdering
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.data.LookupCatalogKind

/**
 * 讀出主檔並依名稱排序；只在 [com.leoho.buyledger.shared.data.DatabaseHandle] 的一次操作內使用
 *
 * @property records 主檔在資料庫的讀寫
 * @param collator 名稱在畫面上的排序規則
 */
internal class LookupCatalogReader(private val records: LookupRecords, collator: NameCollator) {

    /** 主檔名稱的排序 */
    private val ordering = LookupNameOrdering(collator)

    /**
     * 讀出全部主檔，任何一種讀不出來時整個失敗
     *
     * @return 各種主檔都依名稱排序
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException 有費用項目或訂單來源的值讀不懂時
     */
    fun readAll(): LookupCatalog =
        LookupCatalogKind.entries.fold(LookupCatalog()) { catalog, kind -> read(kind, catalog) }

    /**
     * 讀出一種主檔，放進既有的主檔
     *
     * @param kind 要讀的主檔種類
     * @param catalog 其他種類沿用它的內容
     * @return [catalog] 的副本，[kind] 換成讀出並依名稱排序的內容
     * @throws com.leoho.buyledger.shared.data.PersistenceFailureException [kind] 是費用項目或訂單來源，而且有值讀不懂時
     */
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
