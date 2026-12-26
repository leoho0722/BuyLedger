package com.leoho.buyledger.shared.presentation.statistics

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import com.leoho.buyledger.shared.coremodel.LedgerDecimal

/**
 * 轉成放進畫面狀態的正規化十進位字串，超過 38 位有效數字的部分往零捨去
 *
 * @return 平台讀得回的十進位字串
 * @throws IllegalStateException 整數部分超過 38 位，沒有讀得回的寫法時
 */
internal fun BigDecimal.toCanonicalText(): String {
    val readable = checkNotNull(LedgerDecimal.truncatedToCanonicalDigits(this)) { "整數部分超過 38 位" }
    return CanonicalDecimal.format(readable)
}
