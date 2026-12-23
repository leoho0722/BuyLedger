package com.leoho.buyledger.shared.coremodel

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import kotlin.time.Instant

/**
 * 某個時間點的匯率
 *
 * @property date 匯率的時間
 * @property base 基準幣別
 * @property rates 1 單位基準幣別可換多少各幣別
 */
public data class FxRateSnapshot(
    val date: Instant,
    val base: CurrencyCode,
    val rates: Map<CurrencyCode, BigDecimal>,
)
