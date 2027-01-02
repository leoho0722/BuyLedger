package com.leoho.buyledger.shared.coremodel

/**
 * 名稱在畫面上的排序規則，由各平台依語系實作
 *
 * 數字依數值比較，所以 `Item 2` 排在 `Item 10` 之前
 */
public fun interface NameCollator {

    /**
     * 比較兩個名稱的先後
     *
     * @param lhs 左側的名稱
     * @param rhs 右側的名稱
     * @return [lhs] 排在 [rhs] 之前時為負數、之後時為正數，規則視為相同時為 0
     */
    public fun compare(lhs: String, rhs: String): Int
}
