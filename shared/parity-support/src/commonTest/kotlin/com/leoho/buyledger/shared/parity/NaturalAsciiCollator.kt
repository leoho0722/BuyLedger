package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.coremodel.NameCollator

/**
 * 只處理英數與空格的名稱排序，Android host 的測試用它重現 iOS 的順序
 *
 * 連續的數字依數值比較，字母不分大小寫；只差大小寫時小寫在前
 */
internal class NaturalAsciiCollator : NameCollator {

    /**
     * 逐段比較名稱，各段相同時段數少的在前，段數也相同時依原字串反向比較，所以只差大小寫時小寫在前
     *
     * @param lhs 左側的名稱
     * @param rhs 右側的名稱
     * @return [lhs] 排在 [rhs] 之前時為負數、之後時為正數，兩者相同時為 0
     */
    override fun compare(lhs: String, rhs: String): Int {
        val lhsParts = parts(lhs)
        val rhsParts = parts(rhs)
        for ((left, right) in lhsParts.zip(rhsParts)) {
            val order = comparePart(left, right)
            if (order != 0) return order
        }
        val sizeOrder = lhsParts.size.compareTo(rhsParts.size)
        // 小寫字母的字碼比大寫大，所以反過來比
        return if (sizeOrder != 0) sizeOrder else rhs.compareTo(lhs)
    }

    /**
     * 切成連續數字與單一字元
     *
     * @param name 要切開的名稱，切之前先轉成小寫
     * @return 依原順序排列的片段，數字片段是連續的數字，其他片段是單一字元
     */
    private fun parts(name: String): List<String> = partPattern.findAll(name.lowercase()).map { it.value }.toList()

    /**
     * 兩個片段都能轉成 `Long` 時依數值比較，否則依字串比較
     *
     * @param lhs 左側的片段
     * @param rhs 右側的片段
     * @return [lhs] 排在 [rhs] 之前時為負數、之後時為正數，相同時為 0
     */
    private fun comparePart(lhs: String, rhs: String): Int {
        val lhsNumber = lhs.toLongOrNull()
        val rhsNumber = rhs.toLongOrNull()
        return if (lhsNumber != null && rhsNumber != null) lhsNumber.compareTo(rhsNumber) else lhs.compareTo(rhs)
    }

    /** 名稱切分用的常數 */
    private companion object {

        /** 連續的數字，或單一的非數字字元 */
        val partPattern = Regex("[0-9]+|[^0-9]")
    }
}
