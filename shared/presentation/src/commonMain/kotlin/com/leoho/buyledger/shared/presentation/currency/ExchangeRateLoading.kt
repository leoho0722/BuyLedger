package com.leoho.buyledger.shared.presentation.currency

import com.leoho.buyledger.shared.capabilities.CurrencyCatalogProvider
import com.leoho.buyledger.shared.capabilities.ExchangeRateProvider
import com.leoho.buyledger.shared.capabilities.ExchangeRateResult
import com.leoho.buyledger.shared.capabilities.ExchangeRateTable
import com.leoho.buyledger.shared.capabilities.NetworkFailure
import com.leoho.buyledger.shared.capabilities.cachedCodesOrEmpty
import com.leoho.buyledger.shared.capabilities.fetchLatestOrFailure
import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.FxRateSnapshot
import com.leoho.buyledger.shared.coremodel.LookupNameOrdering
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.EffectKey
import kotlin.time.Instant

// 匯率頁、報價與設定頁共用的匯率與幣別讀取

/** 打開匯率頁與報價時的來源幣別 */
internal val initialSourceCurrency: CurrencyCode = CurrencyCode("KRW")

/** 還沒讀到幣別清單時可以選的幣別 */
internal val initialCurrencyCodes: List<String> = listOf("TWD", "KRW", "JPY", "USD", "CNY")

/**
 * 讀取以新台幣為基準的最新匯率；再次讀取時取消上一次
 *
 * @param I 意圖的型別
 * @param key 副作用的鍵
 * @param provider 匯率的來源
 * @param onLoaded 把讀到的匯率與來源名稱轉成意圖，在計算用的派送器執行；服務沒有提供名稱時為 `null`
 * @param onFailed 把失敗的類別轉成意圖
 * @return 讀取的副作用，一定回報一個意圖
 */
internal fun <I : Any> loadExchangeRates(
    key: EffectKey,
    provider: ExchangeRateProvider,
    onLoaded: (snapshot: FxRateSnapshot, source: String?) -> I,
    onFailed: (NetworkFailure) -> I,
): Effect<I> = Effect.Run<I>(
    key = key,
    cancelInFlight = true,
    // 少了這個意圖，未預期的例外會讓畫面一直停在載入中
    failureIntent = onFailed(NetworkFailure.Unclassified),
) {
    when (val result = provider.fetchLatestOrFailure(CurrencyCode.TWD.storedValue)) {
        is ExchangeRateResult.Success -> {
            val snapshot = compute { result.table.toSnapshot() }
            if (snapshot.rates.size < result.table.rates.size) reportLoadFailure("UnreadableRate")
            emit(compute { onLoaded(snapshot, result.table.source) })
        }

        is ExchangeRateResult.Failed -> {
            reportLoadFailure("${result.failure::class.simpleName}")
            emit(onFailed(result.failure))
        }
    }
}

/**
 * 讀取快取的幣別清單，失敗時回報空清單；再次讀取時取消上一次
 *
 * @param I 意圖的型別
 * @param key 副作用的鍵
 * @param provider 幣別清單的來源
 * @param onLoaded 把讀到的幣別代碼轉成意圖
 * @return 讀取的副作用
 */
internal fun <I : Any> loadCurrencyCodes(
    key: EffectKey,
    provider: CurrencyCatalogProvider,
    onLoaded: (List<String>) -> I,
): Effect<I> = Effect.Run<I>(
    key = key,
    cancelInFlight = true,
    failureIntent = null,
) {
    emit(onLoaded(provider.cachedCodesOrEmpty()))
}

/**
 * 決定讀取幣別清單之後可以選的幣別
 *
 * @param codes 讀到的幣別代碼
 * @param current 目前可以選的幣別
 * @param selected 目前選取的幣別，不在 [codes] 時補上
 * @param nameCollator 幣別代碼的排序規則
 * @return 排序後、沒有重複的幣別代碼；[codes] 是空的時和 [current] 相同
 */
internal fun mergedCurrencyCodes(
    codes: List<String>,
    current: List<String>,
    selected: String,
    nameCollator: NameCollator,
): List<String> =
    if (codes.isEmpty()) current else (codes + selected).distinct().sortedWith(LookupNameOrdering(nameCollator))

/**
 * 轉成計算用的匯率
 *
 * @return 不含讀不懂的匯率，那些幣別當作沒有匯率
 */
private fun ExchangeRateTable.toSnapshot(): FxRateSnapshot = FxRateSnapshot(
    date = Instant.fromEpochMilliseconds(timestampEpochMillis),
    base = CurrencyCode(baseCurrencyCode),
    rates = rates
        .mapNotNull { rate ->
            CanonicalDecimal.parse(rate.rate)?.let { CurrencyCode(rate.currencyCode) to it }
        }.toMap(),
)
