package com.leoho.buyledger.shared.domain

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace

/** 是否已結團，有結團日期就是已結團 */
public val Campaign.isSettled: Boolean
    get() = settledDate != null

/**
 * 檢查要儲存的開團名稱是否和其他開團重複
 *
 * 名稱去掉頭尾空白後以 [nameKey] 比對；和 [original] 原本的名稱相同時放行，已經同名的舊資料才能繼續編輯
 *
 * @param name 表單輸入的名稱，可能含頭尾空白
 * @param original 編輯中的開團；新增時為 `null`
 * @return 不是沿用原本的名稱，而且另一個開團已經使用它時為 `true`
 */
public fun List<Campaign>.hasNameConflict(name: String, original: Campaign?): Boolean {
    val key = nameKey(name.trimmedWhitespace())
    if (original != null && key == nameKey(original.name)) return false

    return any { it.id != original?.id && nameKey(it.name.trimmedWhitespace()) == key }
}
