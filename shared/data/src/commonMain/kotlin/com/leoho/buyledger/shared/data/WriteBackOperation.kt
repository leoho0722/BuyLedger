package com.leoho.buyledger.shared.data

import com.leoho.buyledger.shared.data.photo.PhotoFile

/** 共用資料庫提交之後，要在平台原有的資料庫重做的一筆寫入 */
public sealed interface WriteBackOperation {

    /** 寫入函式的名稱，寫進問題紀錄 */
    public val name: String
}

/** [OrderRepository] 的寫入 */
public sealed interface OrderWriteBackOperation : WriteBackOperation {

    /**
     * 新增一筆訂單
     *
     * @property order 新增的訂單
     * @property photos 訂單的照片檔，依顯示的順序
     */
    public data class Create(val order: RawOrder, val photos: List<PhotoFile>) : OrderWriteBackOperation {

        /** 寫入函式的名稱 */
        override val name: String get() = "createOrder"
    }

    /**
     * 以提交後的整筆內容取代訂單，已存在的訂單保留原本的照片
     *
     * @property name 寫入函式的名稱；不只一個函式寫回整筆內容
     * @property orders 提交後的訂單
     * @property newPhotos 這次才新增的訂單的照片；已存在的訂單不列出
     */
    public data class SaveOrders(
        override val name: String,
        val orders: List<RawOrder>,
        val newPhotos: List<OrderPhotos>,
    ) : OrderWriteBackOperation

    /**
     * 新增或更新一筆訂單，並取代它的照片
     *
     * @property order 提交後的訂單
     * @property photos 訂單的照片檔，依顯示的順序
     */
    public data class SavePersistingPhotos(val order: RawOrder, val photos: List<PhotoFile>) :
        OrderWriteBackOperation {

        /** 寫入函式的名稱 */
        override val name: String get() = "saveOrderPersistingPhotos"
    }

    /**
     * 刪除一筆訂單
     *
     * @property orderId 訂單編號
     */
    public data class Remove(val orderId: String) : OrderWriteBackOperation {

        /** 寫入函式的名稱 */
        override val name: String get() = "removeOrder"
    }

    /**
     * 新增合併後的訂單，並把來源訂單標記為已合併
     *
     * @property order 合併後的訂單
     * @property photos 合併後訂單的照片檔，依顯示的順序
     * @property consumedIds 來源訂單的編號
     */
    public data class Merge(
        val order: RawOrder,
        val photos: List<PhotoFile>,
        val consumedIds: List<String>,
    ) : OrderWriteBackOperation {

        /** 寫入函式的名稱 */
        override val name: String get() = "mergeOrders"
    }
}

/**
 * 一筆訂單的照片檔
 *
 * @property orderId 訂單編號
 * @property photos 照片檔，依顯示的順序
 */
public data class OrderPhotos(val orderId: String, val photos: List<PhotoFile>)

/** [CampaignRepository] 的寫入 */
public sealed interface CampaignWriteBackOperation : WriteBackOperation {

    /**
     * 新增或更新開團
     *
     * @property campaign 要儲存的開團
     */
    public data class Save(val campaign: RawCampaign) : CampaignWriteBackOperation {

        /** 寫入函式的名稱 */
        override val name: String get() = "saveCampaign"
    }

    /**
     * 刪除開團與它的提醒，並從訂單移除開團名稱
     *
     * @property campaignId 開團編號
     * @property campaignName 開團名稱
     * @property eventIdentifier 共用資料庫找到的行事曆事件識別碼，沒有提醒時為 `null`；平台以它比對兩邊是否相同
     */
    public data class Remove(
        val campaignId: String,
        val campaignName: String,
        val eventIdentifier: String?,
    ) : CampaignWriteBackOperation {

        /** 寫入函式的名稱 */
        override val name: String get() = "removeCampaign"
    }

    /**
     * 儲存改名後的開團，並更新訂單上的開團名稱
     *
     * @property campaign 改名後的開團
     * @property previousName 改名前的名稱
     */
    public data class Rename(val campaign: RawCampaign, val previousName: String) : CampaignWriteBackOperation {

        /** 寫入函式的名稱 */
        override val name: String get() = "renameCampaign"
    }

    /**
     * 新增或更新開團的提醒
     *
     * @property link 開團的行事曆事件與提醒時間
     */
    public data class SaveReminderLink(val link: RawReminderLink) : CampaignWriteBackOperation {

        /** 寫入函式的名稱 */
        override val name: String get() = "saveReminderLink"
    }

    /**
     * 刪除開團的提醒
     *
     * @property campaignId 開團編號
     */
    public data class RemoveReminderLink(val campaignId: String) : CampaignWriteBackOperation {

        /** 寫入函式的名稱 */
        override val name: String get() = "removeReminderLink"
    }
}

/** [LookupRepository] 的寫入，參數和寫入函式收到的相同，名稱可能還有頭尾空白 */
public sealed interface LookupWriteBackOperation : WriteBackOperation {

    /**
     * 新增主檔項目
     *
     * @property kind 主檔種類
     * @property itemName 項目名稱
     * @property isCardless 是否為無卡付款，只用於付款方式
     * @property isBankTransfer 是否為銀行匯款，只用於付款方式
     */
    public data class AddItem(
        val kind: LedgerLookupKind,
        val itemName: String,
        val isCardless: Boolean,
        val isBankTransfer: Boolean,
    ) : LookupWriteBackOperation {

        /** 寫入函式的名稱 */
        override val name: String get() = "addItem"
    }

    /**
     * 刪除主檔項目
     *
     * @property kind 主檔種類
     * @property itemName 項目名稱
     */
    public data class RemoveItem(val kind: LedgerLookupKind, val itemName: String) : LookupWriteBackOperation {

        /** 寫入函式的名稱 */
        override val name: String get() = "removeItem"
    }

    /**
     * 主檔項目改名，並更新訂單
     *
     * @property kind 主檔種類
     * @property oldName 改名前的名稱
     * @property newName 新名稱
     */
    public data class RenameItem(
        val kind: LedgerManagedLookupKind,
        val oldName: String,
        val newName: String,
    ) : LookupWriteBackOperation {

        /** 寫入函式的名稱 */
        override val name: String get() = "renameItem"
    }

    /**
     * 更新付款方式的名稱與分類，並套用到訂單
     *
     * @property originalName 編輯前的名稱
     * @property newName 編輯後的名稱
     * @property isCardless 是否為無卡付款
     * @property isBankTransfer 是否為銀行匯款
     */
    public data class ApplyPaymentMethodEdit(
        val originalName: String,
        val newName: String,
        val isCardless: Boolean,
        val isBankTransfer: Boolean,
    ) : LookupWriteBackOperation {

        /** 寫入函式的名稱 */
        override val name: String get() = "applyPaymentMethodEdit"
    }

    /**
     * 新增費用項目
     *
     * @property feeItem 要新增的費用項目
     */
    public data class AddFeeItem(val feeItem: RawFeeItem) : LookupWriteBackOperation {

        /** 寫入函式的名稱 */
        override val name: String get() = "addFeeItem"
    }

    /**
     * 刪除費用項目
     *
     * @property itemName 費用項目的名稱
     */
    public data class RemoveFeeItem(val itemName: String) : LookupWriteBackOperation {

        /** 寫入函式的名稱 */
        override val name: String get() = "removeFeeItem"
    }

    /**
     * 更新費用項目，改名時一起更新訂單來源與訂單
     *
     * @property originalName 編輯前的名稱
     * @property edited 編輯後的費用項目
     * @property onCollision 撞名時的處理方式
     */
    public data class UpdateFeeItem(
        val originalName: String,
        val edited: RawFeeItem,
        val onCollision: LedgerFeeItemCollision,
    ) : LookupWriteBackOperation {

        /** 寫入函式的名稱 */
        override val name: String get() = "updateFeeItem"
    }

    /**
     * 更新訂單來源，改名時一起更新訂單
     *
     * @property originalName 編輯前的名稱
     * @property edited 編輯後的訂單來源
     * @property onCollision 撞名時的處理方式
     */
    public data class UpdateOrderSource(
        val originalName: String,
        val edited: RawOrderSource,
        val onCollision: LedgerOrderSourceCollision,
    ) : LookupWriteBackOperation {

        /** 寫入函式的名稱 */
        override val name: String get() = "updateOrderSource"
    }

    /**
     * 讓訂單來源接受一個付款方式，兩者不存在時都會新增
     *
     * @property orderSourceName 訂單來源名稱
     * @property paymentMethodName 付款方式名稱
     * @property isCardless 是否為無卡付款，只在新增付款方式時使用
     * @property isBankTransfer 是否為銀行匯款，只在新增付款方式時使用
     */
    public data class AddAcceptedPaymentMethod(
        val orderSourceName: String,
        val paymentMethodName: String,
        val isCardless: Boolean,
        val isBankTransfer: Boolean,
    ) : LookupWriteBackOperation {

        /** 寫入函式的名稱 */
        override val name: String get() = "addAcceptedPaymentMethod"
    }
}
