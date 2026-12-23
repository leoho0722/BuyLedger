package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.coremodel.NameCollator

/**
 * 只處理英數與空格的名稱排序，Android host 的測試用它重現 iOS 的順序
 *
 * 連續的數字依數值比較，字母不分大小寫；只差大小寫時小寫在前
 */
internal class NaturalAsciiCollator : NameCollator {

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

    /** 切成連續數字與單一字元 */
    private fun parts(name: String): List<String> = partPattern.findAll(name.lowercase()).map { it.value }.toList()

    private fun comparePart(lhs: String, rhs: String): Int {
        val lhsNumber = lhs.toLongOrNull()
        val rhsNumber = rhs.toLongOrNull()
        return if (lhsNumber != null && rhsNumber != null) lhsNumber.compareTo(rhsNumber) else lhs.compareTo(rhs)
    }

    private companion object {
        val partPattern = Regex("[0-9]+|[^0-9]")
    }
}
