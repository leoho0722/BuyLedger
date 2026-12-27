package com.leoho.buyledger.shared.presentation.fx

import com.leoho.buyledger.shared.capabilities.NetworkFailure

/**
 * 匯率頁的狀態
 *
 * @property content 畫面要顯示的內容，由 [draft] 算出
 * @property draft 輸入與讀到的匯率，只給 reducer 使用
 */
@ConsistentCopyVisibility
public data class FxState internal constructor(val content: FxContent, internal val draft: FxDraft) {

    /**
     * 建立只有畫面內容的狀態，供平台的預覽與測試使用
     *
     * @param content 畫面要顯示的內容
     */
    public constructor(content: FxContent) : this(content, FxDraft())
}

/**
 * 匯率頁顯示的內容，金額與匯率都是正規化十進位字串
 *
 * @property isLoading 是否正在讀取匯率；重新讀取時仍顯示上一次的匯率
 * @property loadFailure 最近一次讀取匯率失敗的類別；讀取中或讀取成功後為 `null`
 * @property rateEpochMillis 目前匯率的時間 (Unix 毫秒)；還沒讀到匯率時為 `null`
 * @property rateSource 目前匯率的來源名稱；還沒讀到匯率，或服務沒有提供時為 `null`
 * @property fromCurrencyCode 來源幣別代碼
 * @property amount 輸入的金額，單位是來源幣別
 * @property rate 1 單位來源幣別換得的新台幣；沒有這個幣別的匯率時為 `null`
 * @property convertedTwd 換算後的新台幣金額；沒有這個幣別的匯率，或結果超過能表示的位數時為 `null`
 * @property listedRates 匯率清單的各列，不含新台幣
 * @property availableCurrencyCodes 可以選為來源的幣別代碼，依選單顯示的順序
 * @property presentedPicker 目前開啟的選擇器；沒有時為 `null`
 */
public data class FxContent(
    val isLoading: Boolean,
    val loadFailure: NetworkFailure?,
    val rateEpochMillis: Long?,
    val rateSource: String?,
    val fromCurrencyCode: String,
    val amount: String,
    val rate: String?,
    val convertedTwd: String?,
    val listedRates: List<FxListedRate>,
    val availableCurrencyCodes: List<String>,
    val presentedPicker: FxPicker?,
)

/**
 * 匯率清單的一列
 *
 * @property currencyCode 幣別代碼
 * @property rate 1 單位換得的新台幣，正規化十進位字串；沒有這個幣別的匯率時為 `null`
 */
public data class FxListedRate(val currencyCode: String, val rate: String?)

/** 匯率頁的選擇器 */
public enum class FxPicker {

    /** 來源幣別 */
    CURRENCY,
}
