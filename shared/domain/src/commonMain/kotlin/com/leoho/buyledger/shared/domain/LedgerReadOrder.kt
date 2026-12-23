package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.compareCodePoints

/** 訂單的排列順序，和資料庫讀出的順序相同：日期由新到舊，日期相同時依編號 */
public object LedgerReadOrder : Comparator<LedgerOrder> {

    override fun compare(a: LedgerOrder, b: LedgerOrder): Int {
        val dateOrder = b.date.compareTo(a.date)
        return if (dateOrder != 0) dateOrder else compareCodePoints(a.id, b.id)
    }
}
