package com.leoho.buyledger.shared.presentation.quote

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.capabilities.CurrencyCatalogProvider
import com.leoho.buyledger.shared.capabilities.ExchangeRateProvider
import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.data.LedgerQuerySource
import com.leoho.buyledger.shared.data.LookupCatalogKind
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.domain.OrderFeeEntryResolver
import com.leoho.buyledger.shared.domain.clampedToValidRange
import com.leoho.buyledger.shared.domain.replacingInputValue
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.Next
import com.leoho.buyledger.shared.presentation.Reducer
import com.leoho.buyledger.shared.presentation.currency.loadCurrencyCodes
import com.leoho.buyledger.shared.presentation.currency.loadExchangeRates
import com.leoho.buyledger.shared.presentation.currency.mergedCurrencyCodes
import com.leoho.buyledger.shared.presentation.observeLookupCatalog
import com.leoho.buyledger.shared.presentation.reloadLedger

/** 報價用到的主檔種類，其他種類讀取失敗不影響這一頁 */
private val usedCatalogKinds = listOf(LookupCatalogKind.ORDER_SOURCE, LookupCatalogKind.FEE_ITEM)

/** 報價頁副作用的鍵 */
internal enum class QuoteEffectKey : EffectKey {

    /** 訂閱主檔的查詢，直到 Store 關閉 */
    OBSERVE_CATALOG,

    /** 主檔讀取失敗後，畫面再次出現時要求重新讀取 */
    RELOAD_CATALOG,

    /** 讀取最新的匯率 */
    LOAD_RATES,

    /** 讀取快取的幣別清單 */
    LOAD_CURRENCY_CODES,
}

/**
 * 報價頁的邏輯：讀取主檔、匯率與幣別清單，每次輸入後立刻重算建議售價與成本明細
 *
 * 焦點留在平台端：開啟選擇器或刪除正在輸入的費用時，由畫面收起鍵盤
 *
 * @property lookups 全部主檔的查詢
 * @property exchangeRates 匯率的來源
 * @property currencyCatalog 快取的幣別清單
 * @property nameCollator 名稱與幣別代碼的排序規則
 */
internal class QuoteReducer(
    private val lookups: LedgerQuerySource<LookupCatalogReadResult>,
    private val exchangeRates: ExchangeRateProvider,
    private val currencyCatalog: CurrencyCatalogProvider,
    private val nameCollator: NameCollator,
) : Reducer<QuoteState, QuoteIntent, QuoteOutput> {

    /**
     * 還沒讀到主檔與匯率的狀態
     *
     * @return 來源是韓元、五個數值欄都是 0，沒有訂單來源、付款方式與費用
     */
    override fun initialState(): QuoteState = QuoteDraft().toState(nameCollator)

    /**
     * 處理一個意圖
     *
     * @param state 目前的狀態
     * @param intent 要處理的意圖
     * @return 新的狀態與要啟動的副作用
     */
    override fun reduce(state: QuoteState, intent: QuoteIntent): Next<QuoteState, QuoteIntent, QuoteOutput> {
        val draft = state.draft
        return when (intent) {
            Started -> start(draft)

            QuoteIntent.ScreenAppeared ->
                if (draft.hasAppeared) reloadMissing(draft) else next(draft.copy(hasAppeared = true))

            QuoteIntent.RetryRequested -> reloadRates(draft)

            is CatalogReceived -> next(draft.withCatalog(intent.result))

            CatalogLoadFailed -> next(draft.copy(needsCatalogReload = true))

            is CurrencyCodesReceived -> next(draft.withCurrencyCodes(intent.codes))

            is RatesReceived ->
                next(draft.copy(isLoadingRates = false, rateFailure = null, snapshot = intent.snapshot))

            is RatesLoadFailed -> next(draft.copy(isLoadingRates = false, rateFailure = intent.failure))

            is QuoteIntent.AmountChanged -> next(draft.withAmount(intent.field, intent.value))

            QuoteIntent.CurrencyPickerTapped -> next(draft.presenting(QuotePicker.CURRENCY))

            is QuoteIntent.CurrencySelected ->
                next(draft.copy(fromCurrency = CurrencyCode(intent.code), presentedPicker = null))

            QuoteIntent.OrderSourcePickerTapped -> next(draft.presenting(QuotePicker.ORDER_SOURCE))

            is QuoteIntent.OrderSourceSelected ->
                next(draft.withOrderSource(intent.name).copy(presentedPicker = null))

            QuoteIntent.PaymentMethodPickerTapped ->
                next(if (draft.orderSource.isEmpty()) draft else draft.presenting(QuotePicker.PAYMENT_METHOD))

            is QuoteIntent.PaymentMethodSelected ->
                next(draft.withPaymentMethod(intent.name).copy(presentedPicker = null))

            is QuoteIntent.FeeValueChanged -> next(draft.withFeeValue(intent.name, intent.value))

            is QuoteIntent.FeeDeleted -> next(draft.withoutFee(intent.name))

            QuoteIntent.FeeItemPickerTapped -> next(draft.presenting(QuotePicker.FEE_ITEM))

            is QuoteIntent.FeeItemSelected -> next(draft.withFeeItem(intent.name).copy(presentedPicker = null))

            QuoteIntent.PickerDismissed -> next(draft.copy(presentedPicker = null))
        }
    }

    /**
     * 以新的輸入算出下一個狀態
     *
     * @param draft 新的輸入
     * @param effects 要啟動的副作用
     * @return 內容重算過的狀態與 [effects]
     */
    private fun next(
        draft: QuoteDraft,
        effects: List<Effect<QuoteIntent>> = emptyList(),
    ): Next<QuoteState, QuoteIntent, QuoteOutput> = Next(draft.toState(nameCollator), effects = effects)

    /**
     * 開始訂閱主檔，並讀取匯率與幣別清單
     *
     * @param draft 目前的輸入
     * @return 載入中並啟動三個副作用
     */
    private fun start(draft: QuoteDraft): Next<QuoteState, QuoteIntent, QuoteOutput> {
        val loading = loadMissing(draft)
        return Next(loading.state, effects = listOf(observeCatalog()) + loading.effects)
    }

    /**
     * 畫面再次出現時，重新讀取幣別清單與先前讀取失敗的內容
     *
     * @param draft 目前的輸入
     * @return 同 [loadMissing]，主檔有讀取失敗的內容時一併要求重新讀取
     */
    private fun reloadMissing(draft: QuoteDraft): Next<QuoteState, QuoteIntent, QuoteOutput> {
        val loading = loadMissing(draft)
        if (!draft.needsCatalogReload) return loading
        return Next(loading.state, effects = loading.effects + reloadCatalog())
    }

    /**
     * 重新讀取幣別清單，還沒有匯率時一併讀取匯率
     *
     * @param draft 目前的輸入
     * @return 要讀取匯率時是載入中；已經在讀取匯率時不變
     */
    private fun loadMissing(draft: QuoteDraft): Next<QuoteState, QuoteIntent, QuoteOutput> {
        if (draft.isLoadingRates) return next(draft)
        val currencyCodes = loadCurrencyCodes<QuoteIntent>(
            key = QuoteEffectKey.LOAD_CURRENCY_CODES,
            provider = currencyCatalog,
            onLoaded = { CurrencyCodesReceived(it) },
        )
        if (draft.snapshot != null) return next(draft, effects = listOf(currencyCodes))
        val rates = reloadRates(draft)
        return Next(rates.state, effects = listOf(currencyCodes) + rates.effects)
    }

    /**
     * 重新讀取匯率，不重讀幣別清單
     *
     * @param draft 目前的輸入
     * @return 載入中並開始讀取；已經在讀取時不變
     */
    private fun reloadRates(draft: QuoteDraft): Next<QuoteState, QuoteIntent, QuoteOutput> {
        if (draft.isLoadingRates) return next(draft)
        val rates = loadExchangeRates<QuoteIntent>(
            key = QuoteEffectKey.LOAD_RATES,
            provider = exchangeRates,
            onLoaded = { snapshot, _ -> RatesReceived(snapshot) },
            onFailed = { RatesLoadFailed(it) },
        )
        return next(draft.copy(isLoadingRates = true, rateFailure = null), effects = listOf(rates))
    }

    /**
     * 訂閱主檔的查詢；整次讀取失敗時畫面保留既有的主檔
     *
     * @return 訂閱的副作用
     */
    private fun observeCatalog(): Effect<QuoteIntent> = observeLookupCatalog<QuoteIntent>(
        key = QuoteEffectKey.OBSERVE_CATALOG,
        source = lookups,
        kinds = usedCatalogKinds,
        loadFailed = CatalogLoadFailed,
        received = ::CatalogReceived,
    )

    /**
     * 要求主檔重新讀取，結果由訂閱收到
     *
     * @return 重新讀取的副作用
     */
    private fun reloadCatalog(): Effect<QuoteIntent> = reloadLedger<QuoteIntent>(
        key = QuoteEffectKey.RELOAD_CATALOG,
        sources = listOf(lookups),
        loadFailed = CatalogLoadFailed,
    )

    /**
     * 換成讀到的主檔；第一次讀到費用項目時，帶入套用於新訂單的費用，已經選好訂單來源時再帶入它的費用
     *
     * 之後主檔改變只更新選項，不改費用清單
     *
     * @param result 讀到的主檔；讀取失敗的種類保留原本的內容
     * @return 主檔更新後的輸入
     */
    private fun QuoteDraft.withCatalog(result: LookupCatalogReadResult): QuoteDraft {
        val hasNewFeeItems = LookupCatalogKind.FEE_ITEM !in result.failures
        val isFirstFeeItems = hasNewFeeItems && feeItems == null
        val catalog = result.catalog
        val updated = copy(
            orderSources =
            if (LookupCatalogKind.ORDER_SOURCE in result.failures) orderSources else catalog.orderSourceInfos,
            feeItems = if (hasNewFeeItems) catalog.feeItems else feeItems,
            needsCatalogReload = usedCatalogKinds.any { it in result.failures },
        )
        if (!isFirstFeeItems) return updated
        val initial =
            updated.copy(feeEntries = OrderFeeEntryResolver.newOrderEntries(catalog.feeItems, nameCollator))
        return if (orderSource.isEmpty()) initial else initial.applyingOrderSource(orderSource)
    }

    /**
     * 換成讀到的幣別清單
     *
     * @param codes 讀到的幣別代碼
     * @return 含來源幣別的新清單；[codes] 是空的時保留原本的清單
     */
    private fun QuoteDraft.withCurrencyCodes(codes: List<String>): QuoteDraft = copy(
        availableCurrencyCodes = mergedCurrencyCodes(
            codes = codes,
            current = availableCurrencyCodes,
            selected = fromCurrency.storedValue,
            nameCollator = nameCollator,
        ),
    )

    /**
     * 換掉一個數值欄的值，並限制在不小於 0
     *
     * @param field 數值欄
     * @param text 輸入的十進位字串
     * @return 更新後的輸入；[text] 讀不懂時不變
     */
    private fun QuoteDraft.withAmount(field: QuoteAmountField, text: String): QuoteDraft {
        val value = CanonicalDecimal.parse(text) ?: return this
        return copy(amounts = amounts + (field to maxOf(value, BigDecimal.ZERO)))
    }

    /**
     * 開啟一個選擇器
     *
     * @param picker 要開啟的選擇器
     * @return 開啟後的輸入；已經有選擇器開啟時不變
     */
    private fun QuoteDraft.presenting(picker: QuotePicker): QuoteDraft =
        if (presentedPicker == null) copy(presentedPicker = picker) else this

    /**
     * 換成選定的訂單來源與它帶入的費用
     *
     * @param name 訂單來源名稱
     * @return 更新後的輸入；和目前的來源相同時不變，保留使用者改過的費用
     */
    private fun QuoteDraft.withOrderSource(name: String): QuoteDraft {
        if (nameKey(name) == nameKey(orderSource)) return this
        return applyingOrderSource(name)
    }

    /**
     * 換成訂單來源 [name]，並以它的設定換掉先前來源與付款方式帶入的費用
     *
     * @param name 訂單來源名稱
     * @return 更新後的輸入；這個來源不接受目前的付款方式時清空付款方式
     */
    private fun QuoteDraft.applyingOrderSource(name: String): QuoteDraft {
        val resolution = OrderFeeEntryResolver.selectingOrderSource(
            orderSourceName = name,
            entries = feeEntries,
            paymentMethod = paymentMethod,
            feeItems = feeItems.orEmpty(),
            orderSources = orderSources,
        )
        return copy(
            orderSource = name,
            paymentMethod = resolution.paymentMethod,
            feeEntries = resolution.entries,
        )
    }

    /**
     * 換成選定的付款方式與它帶入的費用
     *
     * @param name 付款方式名稱
     * @return 更新後的輸入；還沒選訂單來源，或和目前的付款方式相同時不變
     */
    private fun QuoteDraft.withPaymentMethod(name: String): QuoteDraft {
        if (orderSource.isEmpty() || nameKey(name) == nameKey(paymentMethod)) return this
        val entries = OrderFeeEntryResolver.selectingPaymentMethod(
            paymentMethodName = name,
            entries = feeEntries,
            orderSource = orderSource,
            feeItems = feeItems.orEmpty(),
            orderSources = orderSources,
        )
        return copy(paymentMethod = name, feeEntries = entries)
    }

    /**
     * 換掉一筆費用的數值，並限制在有效範圍
     *
     * @param name 費用名稱
     * @param text 輸入的十進位字串
     * @return 更新後的輸入；清單內沒有這筆費用或 [text] 讀不懂時不變
     */
    private fun QuoteDraft.withFeeValue(name: String, text: String): QuoteDraft {
        val value = CanonicalDecimal.parse(text) ?: return this
        val key = nameKey(name)
        val entries = feeEntries.map { entry ->
            if (nameKey(entry.name) == key) entry.replacingInputValue(value).clampedToValidRange() else entry
        }
        return copy(feeEntries = entries)
    }

    /**
     * 移除一筆費用
     *
     * @param name 費用名稱
     * @return 更新後的輸入；清單內沒有這筆費用時內容相同
     */
    private fun QuoteDraft.withoutFee(name: String): QuoteDraft {
        val key = nameKey(name)
        return copy(feeEntries = feeEntries.filter { nameKey(it.name) != key })
    }

    /**
     * 以預設值加入一個費用項目
     *
     * @param name 費用項目名稱
     * @return 更新後的輸入；清單內已經有或主檔沒有這個項目時內容相同
     */
    private fun QuoteDraft.withFeeItem(name: String): QuoteDraft = copy(
        feeEntries = OrderFeeEntryResolver.addingFeeItem(name, feeEntries, feeItems.orEmpty(), nameCollator),
    )
}
