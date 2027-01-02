package com.leoho.buyledger.shared.presentation.quote

import com.leoho.buyledger.shared.capabilities.NetworkFailure
import com.leoho.buyledger.shared.coremodel.FeeCalculation

/**
 * 報價頁的狀態
 *
 * @property content 畫面要顯示的內容，由 [draft] 算出
 * @property draft 輸入、主檔與讀到的匯率，只給 reducer 使用
 */
@ConsistentCopyVisibility
public data class QuoteState internal constructor(val content: QuoteContent, internal val draft: QuoteDraft) {

    /**
     * 建立只有畫面內容的狀態，供平台的預覽與測試使用
     *
     * @param content 畫面要顯示的內容
     */
    public constructor(content: QuoteContent) : this(content, QuoteDraft())
}

/**
 * 報價頁顯示的內容
 *
 * @property rateStatus 來源幣別的匯率能不能使用
 * @property fromCurrencyCode 來源幣別代碼
 * @property availableCurrencyCodes 可以選為來源的幣別代碼，依選單顯示的順序
 * @property amounts 五個數值欄的值
 * @property orderSource 訂單來源名稱；還沒選時是空字串
 * @property orderSourceOptions 可以選的訂單來源名稱，順序和主檔相同
 * @property paymentMethod 付款方式名稱；還沒選時是空字串
 * @property paymentMethodOptions 目前訂單來源接受的付款方式名稱，依名稱排序
 * @property fees 費用清單，依加入的順序
 * @property feeItemOptions 還沒加入的費用項目名稱，依名稱排序
 * @property estimate 報價的結果
 * @property presentedPicker 目前開啟的選擇器，一次只有一個；沒有時為 `null`
 */
public data class QuoteContent(
    val rateStatus: QuoteRateStatus,
    val fromCurrencyCode: String,
    val availableCurrencyCodes: List<String>,
    val amounts: QuoteAmounts,
    val orderSource: String,
    val orderSourceOptions: List<String>,
    val paymentMethod: String,
    val paymentMethodOptions: List<String>,
    val fees: List<QuoteFee>,
    val feeItemOptions: List<String>,
    val estimate: QuoteEstimate,
    val presentedPicker: QuotePicker?,
) {

    /** 付款方式能不能選擇；要先選訂單來源 */
    public val isPaymentMethodSelectable: Boolean
        get() = orderSource.isNotEmpty()
}

/**
 * 五個數值欄的值，都是不小於 0 的正規化十進位字串
 *
 * @property itemPrice 商品金額，來源幣別
 * @property foreignDomesticShipping 來源國的當地運費，來源幣別
 * @property domesticShippingTwd 國內運費，新台幣
 * @property internationalShippingTwd 國際運費，新台幣
 * @property targetMarginPercent 目標毛利的百分比，30 是 30%
 */
public data class QuoteAmounts(
    val itemPrice: String,
    val foreignDomesticShipping: String,
    val domesticShippingTwd: String,
    val internationalShippingTwd: String,
    val targetMarginPercent: String,
)

/** 報價頁的數值欄，依畫面由上而下排列；費用的數值另以名稱指定 */
public enum class QuoteAmountField {

    /** 商品金額，來源幣別 */
    ITEM_PRICE,

    /** 來源國的當地運費，來源幣別 */
    FOREIGN_DOMESTIC_SHIPPING,

    /** 國內運費，新台幣 */
    DOMESTIC_SHIPPING_TWD,

    /** 國際運費，新台幣 */
    INTERNATIONAL_SHIPPING_TWD,

    /** 目標毛利的百分比，30 是 30% */
    TARGET_MARGIN_PERCENT,
}

/** 報價頁的選擇器 */
public enum class QuotePicker {

    /** 來源幣別 */
    CURRENCY,

    /** 訂單來源 */
    ORDER_SOURCE,

    /** 付款方式 */
    PAYMENT_METHOD,

    /** 要加入的費用項目 */
    FEE_ITEM,
}

/**
 * 報價的一筆費用
 *
 * @property name 費用名稱，是使用者輸入的文字，清單內不重複
 * @property calculation 計算方式，決定 [value] 的單位
 * @property value 數值欄的正規化十進位字串：比例費用是百分比 (4.56 是 4.56%)，固定金額是新台幣金額
 */
public data class QuoteFee(
    val name: String,
    val calculation: FeeCalculation,
    val value: String,
)

/** 來源幣別的匯率能不能使用 */
public sealed interface QuoteRateStatus {

    /** 正在讀取匯率 */
    public data object Loading : QuoteRateStatus

    /** 可以換算；來源幣別是新台幣時不需要匯率 */
    public data object Usable : QuoteRateStatus

    /**
     * 不能換算，畫面說明原因並提供重試
     *
     * @property failure 最近一次讀取失敗的類別；讀到的匯率裡沒有這個幣別時為 `null`
     */
    public data class Unavailable(val failure: NetworkFailure?) : QuoteRateStatus
}

/** 報價的結果 */
public sealed interface QuoteEstimate {

    /** 沒有可用的匯率 */
    public data object RateUnavailable : QuoteEstimate

    /** 目標毛利加上以收款計算的費率達到 100%，算不出售價 */
    public data object ShareUnavailable : QuoteEstimate

    /** 金額超過能表示的位數，不顯示任何數字 */
    public data object OutOfRange : QuoteEstimate

    /**
     * 算出建議售價，金額都是新台幣的正規化十進位字串
     *
     * @property suggestedTwd 建議售價，無條件進位到 10 元
     * @property profit 以建議售價收款時的獲利；售價是 0 時為 `null`
     * @property costLines 成本明細：商品、三種運費，再接依名稱排序的費用
     * @property totalCostTwd 總成本
     */
    public data class Available(
        val suggestedTwd: String,
        val profit: QuoteProfit?,
        val costLines: List<QuoteCostLine>,
        val totalCostTwd: String,
    ) : QuoteEstimate
}

/**
 * 以建議售價收款時的獲利
 *
 * @property amountTwd 獲利的正規化十進位字串，單位是新台幣
 * @property marginPercent 毛利率百分比的正規化十進位字串，30 是 30%
 */
public data class QuoteProfit(val amountTwd: String, val marginPercent: String)

/**
 * 成本明細的一項
 *
 * @property id 識別字串，同一份明細內不重複
 * @property kind 種類
 * @property amountTwd 金額的正規化十進位字串，單位是新台幣
 * @property share 占總成本的比例，只用於長條；總成本不足 1 元時以 1 元當分母
 */
public data class QuoteCostLine(
    val id: String,
    val kind: QuoteCostKind,
    val amountTwd: String,
    val share: Double,
)

/** 成本明細的種類 */
public sealed interface QuoteCostKind {

    /** 商品成本 */
    public data object ItemCost : QuoteCostKind

    /** 國內運費 */
    public data object DomesticShipping : QuoteCostKind

    /** 國際運費 */
    public data object InternationalShipping : QuoteCostKind

    /** 來源國的當地運費 */
    public data object ForeignDomesticShipping : QuoteCostKind

    /**
     * 一筆費用
     *
     * @property name 費用名稱，是使用者輸入的文字，不翻譯
     */
    public data class Fee(val name: String) : QuoteCostKind
}
