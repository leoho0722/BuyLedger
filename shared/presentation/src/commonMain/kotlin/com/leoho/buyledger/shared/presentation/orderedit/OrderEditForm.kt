package com.leoho.buyledger.shared.presentation.orderedit

import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.coremodel.FeeEntryOrigin
import com.leoho.buyledger.shared.coremodel.FeeRateBase
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.presentation.OrderStatusOption

/**
 * 表單各欄位目前的值；金額是新台幣，商品單價以訂單幣別計
 *
 * @property customerName 客戶名稱，保留使用者輸入的空白
 * @property orderSource 訂單來源名稱；還沒選時是空字串
 * @property categories 商品類別名稱
 * @property status 訂單狀態
 * @property currencyCode 商品幣別代碼
 * @property dateEpochMillis 訂單日期
 * @property paymentMethod 付款方式名稱；還沒選或被清空時是空字串
 * @property reconciliationStatus 對帳狀態
 * @property campaignNames 所屬開團；散單是空清單
 * @property paymentReceiptStatus 收款進度
 * @property itemCost 商品成本
 * @property domesticShipping 國內運費
 * @property internationalShipping 國際運費
 * @property foreignDomesticShipping 來源國的當地運費
 * @property chargedAmount 向客戶收取的金額
 * @property cardlessDeductionAmount 無卡付款的折抵金額
 * @property cardlessSupplementAmount 無卡付款的補款金額
 * @property items 商品明細
 * @property sourceFees 訂單來源與付款方式帶入的費用
 * @property otherFees 其他費用
 * @property notes 備註
 */
public data class OrderEditForm(
    val customerName: String,
    val orderSource: String,
    val categories: List<String>,
    val status: OrderStatus,
    val currencyCode: String,
    val dateEpochMillis: Long,
    val paymentMethod: String,
    val reconciliationStatus: String,
    val campaignNames: List<String>,
    val paymentReceiptStatus: PaymentReceiptStatus,
    val itemCost: OrderEditNumber,
    val domesticShipping: OrderEditNumber,
    val internationalShipping: OrderEditNumber,
    val foreignDomesticShipping: OrderEditNumber,
    val chargedAmount: OrderEditNumber,
    val cardlessDeductionAmount: OrderEditNumber,
    val cardlessSupplementAmount: OrderEditNumber,
    val items: List<OrderEditItem>,
    val sourceFees: List<OrderEditFee>,
    val otherFees: List<OrderEditFee>,
    val notes: String,
)

/**
 * 數值欄的內容
 *
 * @property text 使用者輸入的文字；不是由使用者輸入時是 [value]
 * @property value 正規化十進位字串；[text] 還不是完整數字時是上一次讀得出的值
 */
public data class OrderEditNumber(val text: String, val value: String)

/**
 * 一筆商品明細
 *
 * @property id 商品編號
 * @property name 商品名稱
 * @property quantity 數量
 * @property unitPrice 單價，訂單幣別
 */
public data class OrderEditItem(
    val id: String,
    val name: String,
    val quantity: OrderEditNumber,
    val unitPrice: OrderEditNumber,
)

/**
 * 一筆費用
 *
 * @property name 費用名稱，同一張訂單不重複
 * @property calculation 計算方式，決定 [value] 的單位
 * @property rateBase 比例基準；固定金額時不使用
 * @property value 比例費用是百分比 (4.56 是 4.56%)，固定金額是新台幣金額
 * @property origin 費用來源
 */
public data class OrderEditFee(
    val name: String,
    val calculation: FeeCalculation,
    val rateBase: FeeRateBase,
    val value: OrderEditNumber,
    val origin: FeeEntryOrigin,
)

/** 表單上的一張照片；只帶參照，不帶內容 */
public sealed interface OrderEditPhoto {

    /** 表單內不重複的識別值 */
    public val id: String

    /**
     * 已經保存在照片目錄的照片
     *
     * @property id 表單內不重複的識別值
     * @property sha256 照片內容的雜湊
     * @property byteCount 照片的位元組數
     */
    public data class Saved(
        override val id: String,
        val sha256: String,
        val byteCount: Long,
    ) : OrderEditPhoto

    /**
     * 剛挑選、還在暫存目錄的照片
     *
     * @property id 表單內不重複的識別值
     * @property path 暫存檔路徑
     */
    public data class Staged(override val id: String, val path: String) : OrderEditPhoto
}

/**
 * 平台挑選並正規化好的一張照片
 *
 * @property id 平台給的識別值
 * @property path 暫存檔路徑
 */
public data class OrderPickedPhoto(val id: String, val path: String)

/**
 * 照片區塊的內容
 *
 * @property photos 依顯示順序排列的照片
 * @property maximumCount 一筆訂單的照片上限
 * @property remainingCount 還能加入的張數
 * @property failedImportCount 最近一批挑選中處理失敗的張數
 * @property unavailableCount 草稿還原或改用最新內容時，已經無法取得而移除的張數
 * @property isImporting 是否還有挑選的照片在處理；處理完之前不能儲存
 */
public data class OrderEditPhotoSection(
    val photos: List<OrderEditPhoto>,
    val maximumCount: Int,
    val remainingCount: Int,
    val failedImportCount: Int,
    val unavailableCount: Int,
    val isImporting: Boolean,
)

/**
 * 各選擇器可以選的內容；開啟表單時的值與目前的值即使不在主檔也列在裡面
 *
 * 付款方式與費用項目例外：前者只列目前訂單來源接受的，後者只列還沒加入的
 *
 * @property orderSources 訂單來源名稱，依名稱排序
 * @property categories 商品類別名稱，依名稱排序
 * @property paymentMethods 目前訂單來源接受的付款方式，依名稱排序
 * @property reconciliationStatuses 對帳狀態，依名稱排序
 * @property campaigns 進行中與已經歸屬的開團，依名稱排序
 * @property currencyCodes 幣別代碼，依代碼排序
 * @property statuses 可以選的訂單狀態
 * @property feeItems 還能加入其他費用的費用項目名稱，依名稱排序
 */
public data class OrderEditOptions(
    val orderSources: List<String>,
    val categories: List<String>,
    val paymentMethods: List<String>,
    val reconciliationStatuses: List<String>,
    val campaigns: List<String>,
    val currencyCodes: List<String>,
    val statuses: List<OrderStatusOption>,
    val feeItems: List<String>,
)

/**
 * 由欄位算出的畫面狀態
 *
 * @property isDirty 是否有還沒儲存的修改
 * @property canSave 是否可以儲存；照片還在處理時是 `false`
 * @property hasRequiredFields 客戶名稱、訂單來源與至少一個類別是否都已填寫
 * @property isCardless 付款方式是否為無卡付款，是的話才顯示折抵與補款
 * @property isCardlessDeductionExceeded 折抵是否超過收款金額
 * @property showsReconciliationStatus 是否顯示對帳狀態
 * @property needsPaymentMethodSelection 付款方式不被訂單來源接受而清空，重新選擇之前不能儲存
 * @property isPaymentMethodSelectable 付款方式能不能選擇；要先選訂單來源
 * @property isMergeContext 合併確認或合併產生的訂單，類別與開團可以複選
 * @property hasSourceFeeRate 訂單來源與付款方式的費用是否有比例費用
 * @property hasOtherFeeRate 其他費用是否有比例費用
 * @property isDismissalBlocked 是否不可以用下滑手勢關閉表單
 * @property isAddingInBackground 離開新增表單之後，選項是否還在寫入；期間不能再新增選項，也不能儲存或關閉表單
 */
public data class OrderEditFlags(
    val isDirty: Boolean,
    val canSave: Boolean,
    val hasRequiredFields: Boolean,
    val isCardless: Boolean,
    val isCardlessDeductionExceeded: Boolean,
    val showsReconciliationStatus: Boolean,
    val needsPaymentMethodSelection: Boolean,
    val isPaymentMethodSelectable: Boolean,
    val isMergeContext: Boolean,
    val hasSourceFeeRate: Boolean,
    val hasOtherFeeRate: Boolean,
    val isDismissalBlocked: Boolean,
    val isAddingInBackground: Boolean,
)

/** 衝突比對的欄位，依表單由上而下的順序 */
public enum class OrderEditField {

    /** 客戶名稱 */
    CUSTOMER_NAME,

    /** 訂單來源 */
    ORDER_SOURCE,

    /** 商品類別 */
    CATEGORIES,

    /** 訂單日期 */
    DATE,

    /** 訂單狀態 */
    STATUS,

    /** 幣別 */
    CURRENCY,

    /** 付款方式 */
    PAYMENT_METHOD,

    /** 對帳狀態 */
    RECONCILIATION_STATUS,

    /** 收款金額 */
    CHARGED_AMOUNT,

    /** 無卡折抵 */
    CARDLESS_DEDUCTION,

    /** 無卡補款 */
    CARDLESS_SUPPLEMENT,

    /** 開團 */
    CAMPAIGNS,

    /** 收款進度 */
    PAYMENT_RECEIPT_STATUS,

    /** 商品成本 */
    ITEM_COST,

    /** 來源國的當地運費 */
    FOREIGN_DOMESTIC_SHIPPING,

    /** 國際運費 */
    INTERNATIONAL_SHIPPING,

    /** 國內運費 */
    DOMESTIC_SHIPPING,

    /** 費用，整份當成一個欄位 */
    FEES,

    /** 商品明細，整份當成一個欄位 */
    ITEMS,

    /** 備註 */
    NOTES,

    /** 照片，整份當成一個欄位 */
    PHOTOS,
}

/**
 * 一個衝突的欄位
 *
 * @property field 欄位
 * @property current 目前的內容
 * @property entered 我輸入的內容
 */
public data class OrderConflictField(
    val field: OrderEditField,
    val current: OrderFieldValue,
    val entered: OrderFieldValue,
)

/** 衝突欄位的值，依欄位的種類 */
public sealed interface OrderFieldValue {

    /**
     * 文字欄位與幣別代碼
     *
     * @property text 內容
     */
    public data class Text(val text: String) : OrderFieldValue

    /**
     * 金額
     *
     * @property value 正規化十進位字串
     */
    public data class Amount(val value: String) : OrderFieldValue

    /**
     * 類別與開團
     *
     * @property names 名稱清單
     */
    public data class Names(val names: List<String>) : OrderFieldValue

    /**
     * 訂單日期與時間
     *
     * @property epochMillis 從 1970 年起的毫秒數
     */
    public data class Timestamp(val epochMillis: Long) : OrderFieldValue

    /**
     * 訂單狀態
     *
     * @property status 狀態
     */
    public data class Status(val status: OrderStatus) : OrderFieldValue

    /**
     * 收款進度
     *
     * @property status 收款進度
     */
    public data class Receipt(val status: PaymentReceiptStatus) : OrderFieldValue

    /**
     * 商品明細
     *
     * @property items 全部的商品
     */
    public data class Items(val items: List<OrderEditItem>) : OrderFieldValue

    /**
     * 費用
     *
     * @property fees 全部的費用
     */
    public data class Fees(val fees: List<OrderEditFee>) : OrderFieldValue

    /**
     * 照片
     *
     * @property photos 全部的照片
     */
    public data class Photos(val photos: List<OrderEditPhoto>) : OrderFieldValue
}
