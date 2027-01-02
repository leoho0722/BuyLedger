package com.leoho.buyledger.shared.presentation.orderedit

import com.leoho.buyledger.shared.coremodel.LookupCatalog
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.data.LookupCatalogReadResult
import com.leoho.buyledger.shared.data.OrderSnapshot

/** 訂單表單的意圖；[OrderEditPhase.Editing] 以外的階段忽略修改欄位的意圖 */
public sealed interface OrderEditIntent {

    /** 讀取失敗後重試 */
    public data object RetryRequested : OrderEditIntent

    /** 使用者要求關閉表單；有修改時先確認捨棄 */
    public data object CancelTapped : OrderEditIntent

    /** 確認捨棄修改並關閉 */
    public data object DiscardConfirmed : OrderEditIntent

    /** 繼續編輯 */
    public data object DiscardCancelled : OrderEditIntent

    /** 儲存表單 */
    public data object SaveTapped : OrderEditIntent

    /** 關閉儲存失敗的提示 */
    public data object ProblemDismissed : OrderEditIntent

    /** 衝突時以最新內容繼續：使用者改過的欄位保留輸入，其餘換成目前的內容 */
    public data object ConflictContinueTapped : OrderEditIntent

    /** 衝突時捨棄我的修改並關閉 */
    public data object ConflictDiscardTapped : OrderEditIntent

    /**
     * 修改客戶名稱
     *
     * @property name 輸入的文字
     */
    public data class CustomerNameChanged(val name: String) : OrderEditIntent

    /**
     * 修改備註
     *
     * @property notes 輸入的文字
     */
    public data class NotesChanged(val notes: String) : OrderEditIntent

    /**
     * 修改一個金額欄
     *
     * @property field 金額欄
     * @property text 輸入的文字；不是十進位數字的一部分時忽略
     */
    public data class AmountChanged(val field: OrderEditAmountField, val text: String) : OrderEditIntent

    /**
     * 在日期選擇器選了時間
     *
     * @property epochMillis 選到的時間，只採用到分鐘
     */
    public data class DateChanged(val epochMillis: Long) : OrderEditIntent

    /**
     * 選擇訂單狀態
     *
     * @property status 狀態
     */
    public data class StatusSelected(val status: OrderStatus) : OrderEditIntent

    /**
     * 選擇收款進度
     *
     * @property status 收款進度
     */
    public data class ReceiptStatusSelected(val status: PaymentReceiptStatus) : OrderEditIntent

    /** 新增一筆商品 */
    public data object ItemAddRequested : OrderEditIntent

    /**
     * 修改商品名稱
     *
     * @property itemId 商品編號
     * @property name 輸入的文字
     */
    public data class ItemNameChanged(val itemId: String, val name: String) : OrderEditIntent

    /**
     * 修改商品數量
     *
     * @property itemId 商品編號
     * @property text 輸入的整數文字，超出 1 到 999 時限制在範圍內
     */
    public data class ItemQuantityChanged(val itemId: String, val text: String) : OrderEditIntent

    /**
     * 修改商品單價
     *
     * @property itemId 商品編號
     * @property text 輸入的文字
     */
    public data class ItemUnitPriceChanged(val itemId: String, val text: String) : OrderEditIntent

    /**
     * 刪除商品
     *
     * @property itemIds 商品編號
     */
    public data class ItemsDeleted(val itemIds: List<String>) : OrderEditIntent

    /**
     * 修改費用的數值
     *
     * @property name 費用名稱
     * @property text 輸入的文字；比例費用是百分比
     */
    public data class FeeValueChanged(val name: String, val text: String) : OrderEditIntent

    /**
     * 刪除費用
     *
     * @property name 費用名稱
     */
    public data class FeeDeleted(val name: String) : OrderEditIntent

    /**
     * 開啟一個選擇器
     *
     * @property picker 選擇器
     */
    public data class PickerOpened(val picker: OrderEditPicker) : OrderEditIntent

    /** 關閉選擇器 */
    public data object PickerDismissed : OrderEditIntent

    /**
     * 選擇訂單來源
     *
     * @property name 訂單來源名稱
     */
    public data class OrderSourceSelected(val name: String) : OrderEditIntent

    /**
     * 單選商品類別
     *
     * @property name 類別名稱
     */
    public data class CategorySelected(val name: String) : OrderEditIntent

    /**
     * 複選時切換一個商品類別
     *
     * @property name 類別名稱
     */
    public data class CategoryToggled(val name: String) : OrderEditIntent

    /**
     * 單選開團
     *
     * @property name 開團名稱；空字串代表散單
     */
    public data class CampaignSelected(val name: String) : OrderEditIntent

    /**
     * 複選時切換一個開團
     *
     * @property name 開團名稱
     */
    public data class CampaignToggled(val name: String) : OrderEditIntent

    /**
     * 選擇付款方式
     *
     * @property name 付款方式名稱
     */
    public data class PaymentMethodSelected(val name: String) : OrderEditIntent

    /**
     * 選擇對帳狀態
     *
     * @property name 對帳狀態
     */
    public data class ReconciliationStatusSelected(val name: String) : OrderEditIntent

    /**
     * 選擇幣別
     *
     * @property code 幣別代碼
     */
    public data class CurrencySelected(val code: String) : OrderEditIntent

    /**
     * 加入一筆其他費用
     *
     * @property name 費用項目名稱
     */
    public data class FeeItemSelected(val name: String) : OrderEditIntent

    /**
     * 開啟新增主檔選項的表單
     *
     * @property kind 主檔種類
     */
    public data class AddOptionTapped(val kind: OrderEditOptionKind) : OrderEditIntent

    /**
     * 修改新增選項的名稱
     *
     * @property name 輸入的文字
     */
    public data class AddOptionNameChanged(val name: String) : OrderEditIntent

    /**
     * 修改新增付款方式的無卡分類
     *
     * @property isCardless 是否無卡付款
     */
    public data class AddOptionCardlessChanged(val isCardless: Boolean) : OrderEditIntent

    /**
     * 修改新增付款方式的銀行轉帳分類
     *
     * @property isBankTransfer 是否銀行轉帳
     */
    public data class AddOptionBankTransferChanged(val isBankTransfer: Boolean) : OrderEditIntent

    /** 送出新增的選項 */
    public data object AddOptionSubmitted : OrderEditIntent

    /** 關閉新增選項的表單；有輸入時先確認捨棄 */
    public data object AddOptionCancelTapped : OrderEditIntent

    /** 不詢問就離開新增選項的表單並放棄輸入；寫入中的選項照常寫完，但不會選起它 */
    public data object AddOptionLeft : OrderEditIntent

    /** 確認捨棄新增選項的輸入 */
    public data object AddOptionDiscardConfirmed : OrderEditIntent

    /** 繼續填寫新增選項 */
    public data object AddOptionDiscardCancelled : OrderEditIntent

    /** 平台開始處理一批挑選的照片；處理完之前不能儲存，每一批都要以一次 [PhotosImported] 結束 */
    public data object PhotoImportStarted : OrderEditIntent

    /**
     * 平台處理完一批挑選的照片，全部失敗時也要送出
     *
     * @property photos 寫進暫存目錄的照片，依挑選順序
     * @property failedCount 處理失敗而略過的張數
     */
    public data class PhotosImported(val photos: List<OrderPickedPhoto>, val failedCount: Int) : OrderEditIntent

    /**
     * 移除一張照片
     *
     * @property photoId 照片的識別值
     */
    public data class PhotoRemoved(val photoId: String) : OrderEditIntent
}

/** 表單的金額欄 */
public enum class OrderEditAmountField {

    /** 商品成本 */
    ITEM_COST,

    /** 國內運費 */
    DOMESTIC_SHIPPING,

    /** 國際運費 */
    INTERNATIONAL_SHIPPING,

    /** 來源國的當地運費 */
    FOREIGN_DOMESTIC_SHIPPING,

    /** 收款金額 */
    CHARGED_AMOUNT,

    /** 無卡折抵 */
    CARDLESS_DEDUCTION,

    /** 無卡補款 */
    CARDLESS_SUPPLEMENT,
}

/** 建立 Store 時送出，開始讀取內容與參考資料 */
internal data object Started : OrderEditIntent

/**
 * 讀好要編輯的內容
 *
 * @property session 要編輯的輸入與基底
 * @property catalog 開啟時讀到的主檔
 * @property unavailablePhotoCount 草稿裡已經不在的暫存照片張數
 */
internal data class Opened(
    val session: OrderEditSession,
    val catalog: LookupCatalogReadResult,
    val unavailablePhotoCount: Int,
) : OrderEditIntent

/** 讀取要編輯的內容失敗 */
internal data object OpenFailed : OrderEditIntent

/** 要編輯的訂單或合併來源已不存在 */
internal data object OpenFoundMissing : OrderEditIntent

/** 合併來源在選擇之後改過 */
internal data object OpenFoundSourcesChanged : OrderEditIntent

/** 還原的草稿在行程終止前已經寫入 */
internal data object OpenFoundAlreadySaved : OrderEditIntent

/**
 * 主檔查詢讀到內容
 *
 * @property result 讀到的主檔與失敗的種類
 */
internal data class CatalogReceived(val result: LookupCatalogReadResult) : OrderEditIntent

/**
 * 訂單查詢讀到內容
 *
 * @property names 現有訂單用過的名稱
 */
internal data class UsedNamesReceived(val names: OrderUsedNames) : OrderEditIntent

/** 訂單查詢讀取失敗 */
internal data object OrdersLoadFailed : OrderEditIntent

/**
 * 開團查詢讀到內容
 *
 * @property ongoingNames 依結單日判斷後仍在收單的開團名稱
 */
internal data class CampaignsReceived(val ongoingNames: List<String>) : OrderEditIntent

/** 開團查詢讀取失敗 */
internal data object CampaignsLoadFailed : OrderEditIntent

/**
 * 讀到快取的幣別清單
 *
 * @property codes 幣別代碼；沒有快取時是空清單
 */
internal data class CurrencyCodesReceived(val codes: List<String>) : OrderEditIntent

/**
 * 日期選擇器的時間和現在時間都已取得
 *
 * @property pickedEpochMillis 選到的時間
 * @property nowEpochMillis 現在時間
 */
internal data class CurrentTimeRead(val pickedEpochMillis: Long, val nowEpochMillis: Long) : OrderEditIntent

/**
 * 產生好新商品的編號
 *
 * @property id 商品編號
 */
internal data class ItemIdGenerated(val id: String) : OrderEditIntent

/** 訂單寫入完成 */
internal data object SaveSucceeded : OrderEditIntent

/**
 * 訂單沒有寫入
 *
 * @property replacementOrderId 編號已被使用時換上的新編號，其他失敗是 `null`
 * @property isPhotoUnavailable 是否因為要沿用的照片檔案遺失或毀損
 */
internal data class SaveFailed(val replacementOrderId: String? = null, val isPhotoUnavailable: Boolean = false) :
    OrderEditIntent

/**
 * 訂單已在別處改過
 *
 * @property current 目前保存的訂單與照片
 */
internal data class SaveConflicted(val current: OrderSnapshot) : OrderEditIntent

/** 訂單已在別處刪除 */
internal data object SaveFoundDeleted : OrderEditIntent

/** 合併來源已在別處改過或刪除 */
internal data object SaveFoundSourcesChanged : OrderEditIntent

/**
 * 新的主檔選項寫入完成
 *
 * @property kind 主檔種類
 * @property name 送出的名稱
 * @property orderSourceName 新增付款方式時的訂單來源，沒有時為 `null`
 * @property catalog 寫入後的主檔
 */
internal data class OptionAdded(
    val kind: OrderEditOptionKind,
    val name: String,
    val orderSourceName: String?,
    val catalog: LookupCatalog,
) : OrderEditIntent

/** 新的主檔選項沒有寫入 */
internal data object AddOptionFailed : OrderEditIntent

/** 不會存檔的暫存照片已經處理，不改變畫面 */
internal data object StagedPhotosDiscarded : OrderEditIntent
