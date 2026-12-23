package com.leoho.buyledger.shared.coremodel

/**
 * 名稱的排序，主檔清單、成本圖表、分析頁與客戶名單共用
 *
 * 先依 [collator] 比較，視為相同時再比 code point，不同的名稱一定分得出先後
 */
public class LookupNameOrdering(private val collator: NameCollator) : Comparator<String> {

    override fun compare(a: String, b: String): Int {
        val order = collator.compare(a, b)
        return if (order != 0) order else compareCodePoints(a, b)
    }
}

/**
 * 依 code point 比較兩個字串，和 Swift 比較 `unicodeScalars` 的順序相同
 *
 * 不用 `String.compareTo`：它比較 UTF-16，emoji 會排到 U+E000 之後的字元前面。
 * UTF-8 位元組的順序和 code point 的順序相同
 */
public fun compareCodePoints(lhs: String, rhs: String): Int {
    val lhsBytes = lhs.encodeToByteArray()
    val rhsBytes = rhs.encodeToByteArray()
    for (index in 0 until minOf(lhsBytes.size, rhsBytes.size)) {
        val order = lhsBytes[index].toUByte().compareTo(rhsBytes[index].toUByte())
        if (order != 0) return order
    }
    return lhsBytes.size.compareTo(rhsBytes.size)
}
