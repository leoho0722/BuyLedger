package com.leoho.buyledger.shared.coremodel

import platform.Foundation.NSString
import platform.Foundation.localizedStandardCompare

/** 依裝置語系排序名稱，和「檔案」App 的排序相同 */
public class LocalizedStandardNameCollator : NameCollator {

    /**
     * 以 `localizedStandardCompare` 比較兩個名稱
     *
     * @param lhs 左側的名稱
     * @param rhs 右側的名稱
     * @return [lhs] 排在 [rhs] 之前時為負數、之後時為正數，規則視為相同時為 0
     */
    @Suppress("CAST_NEVER_SUCCEEDS")
    override fun compare(lhs: String, rhs: String): Int = (lhs as NSString).localizedStandardCompare(rhs).toInt()
}
