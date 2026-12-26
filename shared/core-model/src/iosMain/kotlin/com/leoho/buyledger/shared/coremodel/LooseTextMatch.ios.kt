package com.leoho.buyledger.shared.coremodel

import platform.Foundation.NSString
import platform.Foundation.localizedStandardContainsString

/**
 * 寬鬆比對：文字是否包含 [query]，忽略大小寫與變音符號，全形與半形視為不同
 *
 * @param query 要找的文字，不修剪空白；空字串一律符合 (Foundation 對空字串回報不包含，這裡另外處理)
 * @return 是否包含，規則跟著系統的地區設定
 */
@Suppress("CAST_NEVER_SUCCEEDS")
public actual fun String.containsLoosely(query: String): Boolean =
    query.isEmpty() || (this as NSString).localizedStandardContainsString(query)
