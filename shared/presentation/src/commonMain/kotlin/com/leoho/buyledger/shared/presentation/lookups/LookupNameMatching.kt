package com.leoho.buyledger.shared.presentation.lookups

import com.leoho.buyledger.shared.coremodel.nameKey

/**
 * 找出指定名稱的主檔項目
 *
 * 舊資料可能有同一個名稱的兩種 Unicode 寫法；逐字相同的優先，和寫入時挑選基底的方式相同
 *
 * @param T 主檔項目的型別
 * @param name 要找的名稱
 * @param nameOf 取出項目的名稱
 * @return 名稱逐字相同的第一個項目，沒有時是第一個 [nameKey] 相同的；都沒有時為 `null`
 */
internal fun <T> List<T>.firstNamed(name: String, nameOf: (T) -> String): T? {
    val key = nameKey(name)
    return firstOrNull { nameOf(it) == name } ?: firstOrNull { nameKey(nameOf(it)) == key }
}
