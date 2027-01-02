package com.leoho.buyledger.shared.coremodel

import java.text.Normalizer

/** 這個碼位以下是拉丁、希臘與斯拉夫字母；只有這些字母的附加符號視為變音符號 */
private const val DIACRITIC_BASE_LIMIT: Int = 0x0510

/**
 * 寬鬆比對：文字是否包含 [query]，忽略大小寫與變音符號，全形與半形視為不同
 *
 * @param query 要找的文字，不修剪空白；空字串一律符合
 * @return 是否包含
 */
public actual fun String.containsLoosely(query: String): Boolean = looselyFolded().contains(query.looselyFolded())

/**
 * 把只差大小寫或變音符號的文字摺疊成同一個寫法
 *
 * 日文的濁點與半濁點不算變音符號，「か」和「が」仍是兩個字
 *
 * @return 摺疊後的文字
 */
private fun String.looselyFolded(): String {
    var base = ' '
    val stripped = buildString {
        Normalizer.normalize(this@looselyFolded, Normalizer.Form.NFD).forEach { character ->
            val isMark = character.category == CharCategory.NON_SPACING_MARK
            if (!isMark) {
                base = character
            }
            if (!isMark || base.code >= DIACRITIC_BASE_LIMIT) {
                append(character)
            }
        }
    }
    // 先轉大寫再轉小寫，「ß」與「SS」才會相同；希臘字母的詞尾 sigma 另外併入一般寫法
    return Normalizer
        .normalize(stripped, Normalizer.Form.NFC)
        .uppercase()
        .lowercase()
        .replace('ς', 'σ')
}
