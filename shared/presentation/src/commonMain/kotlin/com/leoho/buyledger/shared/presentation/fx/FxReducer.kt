package com.leoho.buyledger.shared.presentation.fx

import com.leoho.buyledger.shared.capabilities.CurrencyCatalogProvider
import com.leoho.buyledger.shared.capabilities.ExchangeRateProvider
import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.FxRateSnapshot
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.domain.twdRate
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.Next
import com.leoho.buyledger.shared.presentation.Reducer
import com.leoho.buyledger.shared.presentation.currency.loadCurrencyCodes
import com.leoho.buyledger.shared.presentation.currency.loadExchangeRates
import com.leoho.buyledger.shared.presentation.currency.mergedCurrencyCodes

/** 匯率頁副作用的鍵 */
internal enum class FxEffectKey : EffectKey {

    /** 讀取最新的匯率 */
    LOAD_RATES,

    /** 讀取快取的幣別清單 */
    LOAD_CURRENCY_CODES,
}

/**
 * 匯率頁的邏輯：讀取匯率與幣別清單，把輸入的金額換算成新台幣
 *
 * @property exchangeRates 匯率的來源
 * @property currencyCatalog 快取的幣別清單
 * @property nameCollator 幣別代碼的排序規則
 */
internal class FxReducer(
    private val exchangeRates: ExchangeRateProvider,
    private val currencyCatalog: CurrencyCatalogProvider,
    private val nameCollator: NameCollator,
) : Reducer<FxState, FxIntent, FxOutput> {

    /**
     * 還沒讀到匯率的狀態
     *
     * @return 來源是韓元、金額是 150,000
     */
    override fun initialState(): FxState = FxDraft().toState()

    /**
     * 處理一個意圖
     *
     * @param state 目前的狀態
     * @param intent 要處理的意圖
     * @return 新的狀態與要啟動的副作用
     */
    override fun reduce(state: FxState, intent: FxIntent): Next<FxState, FxIntent, FxOutput> {
        val draft = state.draft
        return when (intent) {
            Started, FxIntent.RetryRequested -> load(state)

            FxIntent.ScreenAppeared ->
                if (draft.hasAppeared) load(state) else Next(draft.copy(hasAppeared = true).toState())

            is CurrencyCodesReceived -> Next(draft.withCurrencyCodes(intent.codes).toState())

            is RatesReceived -> Next(
                draft
                    .copy(
                        isLoading = false,
                        loadFailure = null,
                        snapshot = intent.snapshot,
                        twdRates = intent.twdRates,
                        rateSource = intent.source,
                    ).toState(),
            )

            is RatesLoadFailed -> Next(draft.copy(isLoading = false, loadFailure = intent.failure).toState())

            is FxIntent.AmountChanged -> {
                val amount = CanonicalDecimal.parse(intent.amount) ?: return Next(state)
                Next(draft.copy(amount = amount).toState())
            }

            FxIntent.CurrencyPickerTapped -> Next(draft.copy(isCurrencyPickerPresented = true).toState())

            is FxIntent.CurrencySelected ->
                Next(draft.copy(fromCurrency = CurrencyCode(intent.code), isCurrencyPickerPresented = false).toState())

            FxIntent.PickerDismissed -> Next(draft.copy(isCurrencyPickerPresented = false).toState())
        }
    }

    /**
     * 讀取匯率與幣別清單
     *
     * @param state 目前的狀態
     * @return 載入中並開始讀取；已經在讀取時不變
     */
    private fun load(state: FxState): Next<FxState, FxIntent, FxOutput> {
        if (state.draft.isLoading) return Next(state)
        return Next(
            state.draft.copy(isLoading = true, loadFailure = null).toState(),
            effects = listOf(
                loadCurrencyCodes<FxIntent>(
                    key = FxEffectKey.LOAD_CURRENCY_CODES,
                    provider = currencyCatalog,
                    onLoaded = { CurrencyCodesReceived(it) },
                ),
                loadExchangeRates<FxIntent>(
                    key = FxEffectKey.LOAD_RATES,
                    provider = exchangeRates,
                    onLoaded = { snapshot, source ->
                        RatesReceived(snapshot = snapshot, twdRates = snapshot.twdRatesByCode(), source = source)
                    },
                    onFailed = { RatesLoadFailed(it) },
                ),
            ),
        )
    }

    /**
     * 換成讀到的幣別清單
     *
     * @param codes 讀到的幣別代碼
     * @return 含來源幣別的新清單；[codes] 是空的時保留原本的清單
     */
    private fun FxDraft.withCurrencyCodes(codes: List<String>): FxDraft = copy(
        availableCurrencyCodes = mergedCurrencyCodes(
            codes = codes,
            current = availableCurrencyCodes,
            selected = fromCurrency.storedValue,
            nameCollator = nameCollator,
        ),
    )
}

/**
 * 算出各幣別對新台幣的匯率
 *
 * @return 幣別代碼與 1 單位換得的新台幣，只含算得出匯率的幣別
 */
private fun FxRateSnapshot.twdRatesByCode(): Map<String, String> = (rates.keys + base)
    .mapNotNull { currency ->
        twdRate(currency)?.let { currency.storedValue to CanonicalDecimal.format(it) }
    }.toMap()
