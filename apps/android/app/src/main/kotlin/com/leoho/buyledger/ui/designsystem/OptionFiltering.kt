package com.leoho.buyledger.ui.designsystem

import com.leoho.buyledger.shared.coremodel.nameKey
import java.text.Normalizer
import java.util.Locale

/** 附加在字母上的符號，例如「é」的重音 */
private val combiningMarks = Regex("\\p{Mn}+")

/**
 * 留下任何一段文字包含關鍵字的選項；不分大小寫與重音符號，順序不變
 *
 * @param T 選項的型別
 * @param options 全部選項
 * @param query 使用者輸入的關鍵字，前後的空白不算；空白時不篩選
 * @param terms 一個選項可以搜尋的文字
 * @return 符合的選項
 */
internal fun <T> matchingOptions(
    options: List<T>,
    query: String,
    terms: (T) -> List<String>,
): List<T> {
    val keyword = query.trim().searchKey()
    if (keyword.isEmpty()) return options
    return options.filter { option -> terms(option).any { keyword in it.searchKey() } }
}

/**
 * 兩個選項是不是同一個；名稱可能有不同的 Unicode 寫法，和共用模組一樣以 [nameKey] 比對
 *
 * @param T 選項的型別
 * @param option 一個選項
 * @param other 另一個選項
 * @return 名稱相同時為 `true`；不是文字的選項以 `==` 比較
 */
internal fun <T> isSameOption(option: T, other: T): Boolean =
    if (option is String && other is String) nameKey(option) == nameKey(other) else option == other

/**
 * 比對用的文字
 *
 * @receiver 原文
 * @return 小寫而且沒有重音符號的文字
 */
private fun String.searchKey(): String =
    Normalizer.normalize(this, Normalizer.Form.NFD).replace(combiningMarks, "").lowercase(Locale.ROOT)
