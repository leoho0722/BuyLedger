package com.leoho.buyledger.shared.presentation.fx

import com.leoho.buyledger.shared.capabilities.NetworkFailure
import com.leoho.buyledger.shared.coremodel.FXRateSnapshot

/** 匯率頁處理的意圖；副作用回報用的意圖是 `internal`，Swift 看不到也送不出 */
public sealed interface FXIntent {

    /** 畫面出現；建立時已經開始讀取，所以第二次起才重新讀取 */
    public data object ScreenAppeared : FXIntent

    /** 使用者要求重新讀取匯率與幣別清單 */
    public data object RetryRequested : FXIntent

    /**
     * 使用者輸入金額或點選快捷金額
     *
     * @property amount 十進位字串，單位是來源幣別；讀不懂時忽略，不當成 0
     */
    public data class AmountChanged(val amount: String) : FXIntent

    /** 使用者點選來源幣別，開啟幣別選擇器 */
    public data object CurrencyPickerTapped : FXIntent

    /**
     * 使用者選定來源幣別
     *
     * @property code 幣別代碼
     */
    public data class CurrencySelected(val code: String) : FXIntent

    /** 使用者沒有選擇就關閉選擇器 */
    public data object PickerDismissed : FXIntent
}

/** 開始讀取匯率與幣別清單，Store 建立後立刻送出一次 */
internal data object Started : FXIntent

/**
 * 幣別清單讀取完成
 *
 * @property codes 快取的幣別代碼；沒有快取或讀取失敗時是空清單
 */
internal data class CurrencyCodesReceived(val codes: List<String>) : FXIntent

/**
 * 讀到匯率
 *
 * @property snapshot 換算金額用的匯率
 * @property twdRates 各幣別代碼 1 單位換得的新台幣
 * @property source 匯率的來源名稱；服務沒有提供時為 `null`
 */
internal data class RatesReceived(
    val snapshot: FXRateSnapshot,
    val twdRates: Map<String, String>,
    val source: String?,
) : FXIntent

/**
 * 讀取匯率失敗
 *
 * @property failure 失敗的類別
 */
internal data class RatesLoadFailed(val failure: NetworkFailure) : FXIntent
