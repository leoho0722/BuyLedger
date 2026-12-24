package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.LedgerOrder
import com.leoho.buyledger.shared.coremodel.compareCodePoints

/** 訂單的排列順序，和資料庫讀出的順序相同：日期由新到舊，日期相同時依編號 */
public object LedgerReadOrder : Comparator<LedgerOrder> {

    /**
     * 比較兩筆訂單的排列順序
     *
     * @param a 一筆訂單
     * @param b 另一筆訂單
     * @return [a] 排在前面時為負數、排在後面時為正數，日期與編號都相同時為 0
     */
    override fun compare(a: LedgerOrder, b: LedgerOrder): Int {
        val dateOrder = b.date.compareTo(a.date)
        return if (dateOrder != 0) dateOrder else compareCodePoints(a.id, b.id)
    }
}
