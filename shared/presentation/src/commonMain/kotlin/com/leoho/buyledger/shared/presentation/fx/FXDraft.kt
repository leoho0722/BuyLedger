package com.leoho.buyledger.shared.presentation.fx

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.capabilities.NetworkFailure
import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.FXRateSnapshot
import com.leoho.buyledger.shared.domain.twdAmount
import com.leoho.buyledger.shared.presentation.currency.initialCurrencyCodes
import com.leoho.buyledger.shared.presentation.currency.initialSourceCurrency

/**
 * 匯率頁的輸入與讀到的匯率，畫面的內容都由它算出；預設值是剛打開畫面時的樣子
 *
 * @property fromCurrency 來源幣別
 * @property amount 輸入的金額，單位是來源幣別
 * @property availableCurrencyCodes 可以選為來源的幣別代碼，依選單顯示的順序
 * @property isCurrencyPickerPresented 是否開啟來源幣別的選擇器
 * @property isLoading 是否正在讀取匯率
 * @property loadFailure 最近一次讀取匯率失敗的類別；讀取中或讀取成功後為 `null`
 * @property snapshot 最近一次讀到的匯率；還沒讀到時為 `null`
 * @property twdRates 各幣別代碼 1 單位換得的新台幣，由 [snapshot] 算出，不必每次輸入都重算
 * @property rateSource [snapshot] 的來源名稱；還沒讀到匯率，或服務沒有提供時為 `null`
 * @property hasAppeared 畫面是否已經出現過
 */
internal data class FXDraft(
    val fromCurrency: CurrencyCode = initialSourceCurrency,
    val amount: BigDecimal = BigDecimal.fromInt(150_000),
    val availableCurrencyCodes: List<String> = initialCurrencyCodes,
    val isCurrencyPickerPresented: Boolean = false,
    val isLoading: Boolean = false,
    val loadFailure: NetworkFailure? = null,
    val snapshot: FXRateSnapshot? = null,
    val twdRates: Map<String, String> = emptyMap(),
    val rateSource: String? = null,
    val hasAppeared: Boolean = false,
) {

    /**
     * 算出畫面的內容
     *
     * @return 內容與這份輸入一致的狀態
     */
    fun toState(): FXState = FXState(
        content = FXContent(
            isLoading = isLoading,
            loadFailure = loadFailure,
            rateEpochMillis = snapshot?.date?.toEpochMilliseconds(),
            rateSource = rateSource,
            fromCurrencyCode = fromCurrency.storedValue,
            amount = CanonicalDecimal.format(amount),
            rate = rate(fromCurrency.storedValue),
            convertedTwd = convertedTwd()?.let { CanonicalDecimal.format(it) },
            listedRates = availableCurrencyCodes
                .filter { it != CurrencyCode.TWD.storedValue }
                .map { FXListedRate(currencyCode = it, rate = rate(it)) },
            availableCurrencyCodes = availableCurrencyCodes,
            isCurrencyPickerPresented = isCurrencyPickerPresented,
        ),
        draft = this,
    )

    /**
     * 查詢一個幣別對新台幣的匯率；新台幣不需要讀到的匯率
     *
     * @param currencyCode 幣別代碼
     * @return 1 單位換得的新台幣；沒有這個幣別的匯率時為 `null`
     */
    private fun rate(currencyCode: String): String? =
        if (currencyCode == CurrencyCode.TWD.storedValue) "1" else twdRates[currencyCode]

    /**
     * 把輸入的金額換算成新台幣；來源是新台幣時不需要匯率
     *
     * @return 新台幣金額；沒有這個幣別的匯率，或結果超過能表示的位數時為 `null`
     */
    private fun convertedTwd(): BigDecimal? =
        if (fromCurrency == CurrencyCode.TWD) amount else snapshot?.twdAmount(amount, fromCurrency)
}
