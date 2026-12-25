package com.leoho.buyledger.shared.coremodel

/**
 * 寬鬆比對：文字是否包含 [query]，忽略大小寫與變音符號，全形與半形視為不同
 *
 * 類別選擇器、合併來源與選項選擇器的搜尋用它；訂單清單的搜尋要分辨變音符號，不用它
 *
 * 平台做法：iOS 用系統的 `localizedStandardContains`，Android 自行摺疊兩邊文字
 *
 * @param query 要找的文字，不修剪空白；空字串一律符合
 * @return 是否包含
 */
public expect fun String.containsLoosely(query: String): Boolean
