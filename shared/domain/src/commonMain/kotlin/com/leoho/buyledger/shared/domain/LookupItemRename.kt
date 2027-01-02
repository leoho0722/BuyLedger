package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace

/**
 * 一次主檔改名
 *
 * @property oldName 改名前的名稱
 * @property newName 輸入的新名稱，可能含頭尾空白
 */
public data class LookupItemRename(val oldName: String, val newName: String) {

    /** 去掉頭尾空白的新名稱；空白或和 [oldName] 是同一個名稱時為 `null`，表示不需要改名 */
    public val normalizedNewName: String?
        get() = newName
            .trimmedWhitespace()
            .takeIf { it.isNotEmpty() && nameKey(it) != nameKey(oldName) }
}
