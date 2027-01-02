package com.leoho.buyledger.shared.presentation.fx

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.capabilities.ExchangeRate
import com.leoho.buyledger.shared.capabilities.ExchangeRateTable
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.FXRateSnapshot
import kotlin.time.Instant

// 匯率頁與報價頁的測試共用的匯率

/** 測試用匯率的時間 (Unix 毫秒) */
internal const val FIXTURE_RATE_EPOCH_MILLIS = 123_000L

/**
 * 平台回傳的匯率表，時間是 [FIXTURE_RATE_EPOCH_MILLIS]
 *
 * @param rates 幣別代碼與 1 單位基準幣別可換的數量
 * @param base 基準幣別代碼
 * @param source 匯率的來源名稱
 * @return 新的 [ExchangeRateTable]
 */
internal fun makeRateTable(
    vararg rates: Pair<String, String>,
    base: String = "TWD",
    source: String? = null,
) = ExchangeRateTable(
    timestampEpochMillis = FIXTURE_RATE_EPOCH_MILLIS,
    baseCurrencyCode = base,
    rates = rates.map { (code, rate) -> ExchangeRate(currencyCode = code, rate = rate) },
    source = source,
)

/**
 * 計算用的匯率，時間是 [FIXTURE_RATE_EPOCH_MILLIS]
 *
 * @param rates 幣別代碼與 1 單位基準幣別可換的數量
 * @param base 基準幣別代碼
 * @return 新的 [FXRateSnapshot]
 */
internal fun makeSnapshot(vararg rates: Pair<String, String>, base: String = "TWD") = FXRateSnapshot(
    date = Instant.fromEpochMilliseconds(FIXTURE_RATE_EPOCH_MILLIS),
    base = CurrencyCode(base),
    rates = rates.associate { (code, rate) -> CurrencyCode(code) to BigDecimal.parseString(rate) },
)
