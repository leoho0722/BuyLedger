package com.leoho.buyledger.shared.presentation.quote

import com.ionspin.kotlin.bignum.decimal.BigDecimal
import com.leoho.buyledger.shared.capabilities.NetworkFailure
import com.leoho.buyledger.shared.coremodel.CanonicalDecimal
import com.leoho.buyledger.shared.coremodel.CurrencyCode
import com.leoho.buyledger.shared.coremodel.FeeItemInfo
import com.leoho.buyledger.shared.coremodel.FxRateSnapshot
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderFeeEntry
import com.leoho.buyledger.shared.coremodel.OrderSourceInfo
import com.leoho.buyledger.shared.domain.OrderFeeEntryResolver
import com.leoho.buyledger.shared.domain.inputValue
import com.leoho.buyledger.shared.presentation.currency.initialCurrencyCodes
import com.leoho.buyledger.shared.presentation.currency.initialSourceCurrency

/**
 * 報價頁的輸入、主檔與讀到的匯率，畫面的內容都由它算出；預設值是剛打開畫面時的樣子
 *
 * @property fromCurrency 來源幣別
 * @property availableCurrencyCodes 可以選為來源的幣別代碼，依選單顯示的順序
 * @property amounts 五個數值欄的值，都不小於 0
 * @property orderSource 訂單來源名稱；還沒選時是空字串
 * @property paymentMethod 付款方式名稱；還沒選時是空字串
 * @property feeEntries 費用清單
 * @property orderSources 訂單來源主檔
 * @property feeItems 費用項目主檔；還沒成功讀到時為 `null`
 * @property needsCatalogReload 最近一次讀取主檔時，報價用到的種類是否有失敗的
 * @property snapshot 最近一次讀到的匯率；還沒讀到時為 `null`
 * @property isLoadingRates 是否正在讀取匯率
 * @property rateFailure 最近一次讀取匯率失敗的類別；讀取中或讀取成功後為 `null`
 * @property presentedPicker 目前開啟的選擇器；沒有時為 `null`
 * @property hasAppeared 畫面是否已經出現過
 */
internal data class QuoteDraft(
    val fromCurrency: CurrencyCode = initialSourceCurrency,
    val availableCurrencyCodes: List<String> = initialCurrencyCodes,
    val amounts: Map<QuoteAmountField, BigDecimal> = QuoteAmountField.entries.associateWith { BigDecimal.ZERO },
    val orderSource: String = "",
    val paymentMethod: String = "",
    val feeEntries: List<OrderFeeEntry> = emptyList(),
    val orderSources: List<OrderSourceInfo> = emptyList(),
    val feeItems: List<FeeItemInfo>? = null,
    val needsCatalogReload: Boolean = false,
    val snapshot: FxRateSnapshot? = null,
    val isLoadingRates: Boolean = false,
    val rateFailure: NetworkFailure? = null,
    val presentedPicker: QuotePicker? = null,
    val hasAppeared: Boolean = false,
) {

    /**
     * 查詢一個數值欄的值
     *
     * @param field 數值欄
     * @return 不小於 0 的數值，單位依欄位
     */
    fun amount(field: QuoteAmountField): BigDecimal = amounts.getValue(field)

    /**
     * 以目前讀到的主檔建立費用的帶入規則
     *
     * @param nameCollator 名稱在畫面上的排序規則
     * @return 使用這份費用項目與訂單來源；費用項目還沒讀到時視為沒有
     */
    fun feeEntryResolver(nameCollator: NameCollator): OrderFeeEntryResolver =
        OrderFeeEntryResolver(feeItems.orEmpty(), orderSources, nameCollator)

    /**
     * 算出畫面的內容
     *
     * @param nameCollator 名稱在畫面上的排序規則
     * @return 內容與這份輸入一致的狀態
     */
    fun toState(nameCollator: NameCollator): QuoteState {
        val estimate = calculateEstimate(nameCollator)
        val resolver = feeEntryResolver(nameCollator)
        val content = QuoteContent(
            rateStatus = when {
                isLoadingRates -> QuoteRateStatus.Loading
                estimate != QuoteEstimate.RateUnavailable -> QuoteRateStatus.Usable
                else -> QuoteRateStatus.Unavailable(rateFailure)
            },
            fromCurrencyCode = fromCurrency.storedValue,
            availableCurrencyCodes = availableCurrencyCodes,
            amounts = QuoteAmounts(
                itemPrice = amountText(QuoteAmountField.ITEM_PRICE),
                foreignDomesticShipping = amountText(QuoteAmountField.FOREIGN_DOMESTIC_SHIPPING),
                domesticShippingTwd = amountText(QuoteAmountField.DOMESTIC_SHIPPING_TWD),
                internationalShippingTwd = amountText(QuoteAmountField.INTERNATIONAL_SHIPPING_TWD),
                targetMarginPercent = amountText(QuoteAmountField.TARGET_MARGIN_PERCENT),
            ),
            orderSource = orderSource,
            orderSourceOptions = orderSources.map { it.name },
            paymentMethod = paymentMethod,
            paymentMethodOptions = resolver.acceptedPaymentMethodNames(orderSource),
            fees = feeEntries.map { QuoteFee(it.name, it.calculation, CanonicalDecimal.format(it.inputValue)) },
            feeItemOptions = resolver.addableFeeItems(feeEntries).map { it.name },
            estimate = estimate,
            presentedPicker = presentedPicker,
        )
        return QuoteState(content, draft = this)
    }

    /**
     * 把一個數值欄的值寫成畫面狀態的文字
     *
     * @param field 數值欄
     * @return 正規化十進位字串
     */
    private fun amountText(field: QuoteAmountField): String = CanonicalDecimal.format(amount(field))
}
