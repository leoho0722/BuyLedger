package com.leoho.buyledger.shared.coremodel

/**
 * 把同一個字的不同寫法統一成組合形式，搜尋文字時兩邊都先轉換
 *
 * 比較整個名稱用 [nameKey]。搜尋不能用它：分解形式會讓「か」找到「が」，因為後者拆成「か」加濁點
 *
 * @param text 原本的文字
 * @return [text] 的組合形式 (NFC)
 */
public expect fun composedText(text: String): String
