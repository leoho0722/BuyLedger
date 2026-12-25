package com.leoho.buyledger.shared.presentation.quote

import com.leoho.buyledger.shared.capabilities.NetworkFailure
import com.leoho.buyledger.shared.coremodel.FxRateSnapshot
import com.leoho.buyledger.shared.data.LookupCatalogReadResult

/** 報價頁處理的意圖；副作用回報用的意圖是 `internal`，Swift 看不到也送不出 */
public sealed interface QuoteIntent {

    /** 畫面出現；建立時已經開始讀取，所以第二次起才重新讀取幣別清單，還沒有匯率時一併讀取匯率 */
    public data object ScreenAppeared : QuoteIntent

    /** 使用者要求重新讀取匯率 */
    public data object RetryRequested : QuoteIntent

    /**
     * 使用者修改一個數值欄，每次按鍵送一次
     *
     * @property field 修改的欄位
     * @property value 十進位字串；小於 0 時當作 0，讀不懂時忽略，不當成 0
     */
    public data class AmountChanged(val field: QuoteAmountField, val value: String) : QuoteIntent

    /** 使用者點選來源幣別，開啟幣別選擇器 */
    public data object CurrencyPickerTapped : QuoteIntent

    /**
     * 使用者選定來源幣別
     *
     * @property code 幣別代碼
     */
    public data class CurrencySelected(val code: String) : QuoteIntent

    /** 使用者點選訂單來源，開啟訂單來源選擇器 */
    public data object OrderSourcePickerTapped : QuoteIntent

    /**
     * 使用者選定訂單來源
     *
     * @property name 訂單來源名稱
     */
    public data class OrderSourceSelected(val name: String) : QuoteIntent

    /** 使用者點選付款方式，開啟付款方式選擇器；還沒選訂單來源時忽略 */
    public data object PaymentMethodPickerTapped : QuoteIntent

    /**
     * 使用者選定付款方式
     *
     * @property name 付款方式名稱
     */
    public data class PaymentMethodSelected(val name: String) : QuoteIntent

    /**
     * 使用者修改一筆費用的數值，每次按鍵送一次
     *
     * @property name 費用名稱；清單內沒有時忽略
     * @property value 十進位字串，比例費用是百分比，固定金額是新台幣金額；讀不懂時忽略，不當成 0
     */
    public data class FeeValueChanged(val name: String, val value: String) : QuoteIntent

    /**
     * 使用者刪除一筆費用
     *
     * @property name 費用名稱
     */
    public data class FeeDeleted(val name: String) : QuoteIntent

    /** 使用者點選加入費用，開啟費用項目選擇器 */
    public data object FeeItemPickerTapped : QuoteIntent

    /**
     * 使用者選定要加入的費用項目
     *
     * @property name 費用項目名稱
     */
    public data class FeeItemSelected(val name: String) : QuoteIntent

    /** 使用者沒有選擇就關閉選擇器 */
    public data object PickerDismissed : QuoteIntent
}

/** 開始讀取主檔、匯率與幣別清單，Store 建立後立刻送出一次 */
internal data object Started : QuoteIntent

/**
 * 主檔讀取完成
 *
 * @property result 讀到的主檔與讀取失敗的種類
 */
internal data class CatalogReceived(val result: LookupCatalogReadResult) : QuoteIntent

/** 整次讀取主檔失敗，或無法要求重新讀取 */
internal data object CatalogLoadFailed : QuoteIntent

/**
 * 幣別清單讀取完成
 *
 * @property codes 快取的幣別代碼；沒有快取或讀取失敗時是空清單
 */
internal data class CurrencyCodesReceived(val codes: List<String>) : QuoteIntent

/**
 * 讀到匯率
 *
 * @property snapshot 換算金額用的匯率
 */
internal data class RatesReceived(val snapshot: FxRateSnapshot) : QuoteIntent

/**
 * 讀取匯率失敗
 *
 * @property failure 失敗的類別
 */
internal data class RatesLoadFailed(val failure: NetworkFailure) : QuoteIntent
