package com.leoho.buyledger.shared.coremodel

import platform.Foundation.NSString
import platform.Foundation.localizedStandardCompare

/** 依裝置語系排序名稱，和「檔案」App 的排序相同 */
public class LocalizedStandardNameCollator : NameCollator {

    @Suppress("CAST_NEVER_SUCCEEDS")
    override fun compare(lhs: String, rhs: String): Int = (lhs as NSString).localizedStandardCompare(rhs).toInt()
}
