@file:UseSerializers(OrderStatusSerializer::class, PaymentReceiptStatusSerializer::class)

package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.domain.FeeItemCollisionPolicy
import com.leoho.buyledger.shared.domain.LookupKind
import com.leoho.buyledger.shared.domain.OrderSourceCollisionPolicy
import kotlinx.serialization.KSerializer
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
import kotlinx.serialization.UseSerializers
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.JsonTransformingSerializer
import kotlinx.serialization.json.jsonObject
import kotlinx.serialization.json.jsonPrimitive

/**
 * 情境對照檔的一個操作，名稱與參數和 Swift 的 `RepositoryOperation` 相同
 *
 * 訂單的照片是 Base64，寫進資料庫時才換成照片檔
 */
@Serializable
internal sealed interface RepositoryOperation {

    /** 讀取全部訂單，不含照片 */
    @Serializable
    @SerialName("fetchOrders")
    data object FetchOrders : RepositoryOperation

    /**
     * 新增一筆訂單，編號已存在時不寫入
     *
     * @property order 要新增的訂單
     */
    @Serializable
    @SerialName("createOrder")
    class CreateOrder(val order: ParityOrder) : RepositoryOperation

    /**
     * 以目前保存的內容為基底更新一筆訂單，照片維持原樣
     *
     * @property order 要儲存的訂單
     */
    @Serializable
    @SerialName("saveOrder")
    class SaveOrder(val order: ParityOrder) : RepositoryOperation

    /**
     * 在一個交易內更新多筆訂單的狀態，看到的狀態是目前保存的狀態
     *
     * @property ids 要更新的訂單編號，都要是既有的訂單
     * @property status 新的狀態
     */
    @Serializable
    @SerialName("updateStatus")
    class UpdateStatus(val ids: List<String>, val status: OrderStatus) : RepositoryOperation

    /**
     * 更新一筆訂單的收款狀態，看到的狀態是目前保存的狀態
     *
     * @property id 訂單編號
     * @property status 新的收款狀態
     */
    @Serializable
    @SerialName("updateReceiptStatus")
    class UpdateReceiptStatus(val id: String, val status: PaymentReceiptStatus) : RepositoryOperation

    /**
     * 讀取一筆訂單的照片檔
     *
     * @property id 訂單編號
     */
    @Serializable
    @SerialName("fetchOrderPhotos")
    class FetchOrderPhotos(val id: String) : RepositoryOperation

    /**
     * 以目前保存的內容為基底更新一筆訂單，並以傳入的照片取代原本的照片
     *
     * @property order 要儲存的訂單
     */
    @Serializable
    @SerialName("saveOrderPersistingPhotos")
    class SaveOrderPersistingPhotos(val order: ParityOrder) : RepositoryOperation

    /**
     * 刪除訂單，沒有其他訂單引用的照片檔一併刪除
     *
     * @property id 訂單編號
     */
    @Serializable
    @SerialName("removeOrder")
    class RemoveOrder(val id: String) : RepositoryOperation

    /**
     * 以目前保存的來源訂單合併，新增合併後的訂單並把來源標記為已合併
     *
     * @property newOrder 合併後的訂單
     * @property consumedIds 來源訂單的編號，都要是既有的訂單，對照檔中的鍵為 `consumedIDs`
     */
    @Serializable
    @SerialName("mergeOrders")
    class MergeOrders(val newOrder: ParityOrder, @SerialName("consumedIDs") val consumedIds: List<String>) :
        RepositoryOperation

    /** 讀取全部開團 */
    @Serializable
    @SerialName("fetchCampaigns")
    data object FetchCampaigns : RepositoryOperation

    /**
     * 新增開團，或以目前保存的開團為基底更新它
     *
     * @property campaign 要儲存的開團
     */
    @Serializable
    @SerialName("saveCampaign")
    class SaveCampaign(val campaign: ParityCampaign) : RepositoryOperation

    /**
     * 刪除開團與它的提醒，並從訂單移除開團名稱
     *
     * @property id 開團編號
     * @property name 開團名稱；刪除時改用資料庫保存的名稱，不使用它
     */
    @Serializable
    @SerialName("removeCampaign")
    class RemoveCampaign(val id: String, val name: String) : RepositoryOperation

    /**
     * 以目前保存的開團為基底改名，並更新訂單上的開團名稱
     *
     * @property campaign 改名後的開團
     * @property previousName 改名前的開團名稱；改用基底的名稱，不使用它
     */
    @Serializable
    @SerialName("renameCampaign")
    class RenameCampaign(val campaign: ParityCampaign, val previousName: String) : RepositoryOperation

    /** 讀取每個開團的提醒 */
    @Serializable
    @SerialName("fetchReminderLinks")
    data object FetchReminderLinks : RepositoryOperation

    /**
     * 新增或更新開團的提醒
     *
     * @property link 要儲存的提醒
     */
    @Serializable
    @SerialName("saveReminderLink")
    class SaveReminderLink(val link: ParityDataset.ReminderLink) : RepositoryOperation

    /**
     * 刪除開團的全部提醒
     *
     * @property campaignId 開團編號，對照檔中的鍵為 `campaignID`
     */
    @Serializable
    @SerialName("removeReminderLink")
    class RemoveReminderLink(@SerialName("campaignID") val campaignId: String) : RepositoryOperation

    /** 讀取全部主檔 */
    @Serializable
    @SerialName("fetchCatalog")
    data object FetchCatalog : RepositoryOperation

    /**
     * 新增主檔項目，名稱是空白時不寫入，已有相同名稱時只有付款方式會更新分類
     *
     * @property kind 主檔的種類
     * @property name 要新增的名稱
     * @property flags 付款方式的分類，其他種類的主檔不使用
     */
    @Serializable
    @SerialName("addItem")
    class AddItem(
        val kind: Kind,
        val name: String,
        val flags: ParityPaymentMethodFlags,
    ) : RepositoryOperation

    /**
     * 刪除主檔項目，訂單保留原本的名稱，付款方式另外從訂單來源移除
     *
     * @property kind 主檔的種類
     * @property name 要刪除的名稱
     */
    @Serializable
    @SerialName("removeItem")
    class RemoveItem(val kind: Kind, val name: String) : RepositoryOperation

    /**
     * 改名主檔項目並更新訂單，新名稱已存在時併入它
     *
     * @property kind 主檔的種類，改名只支援商品類別與對帳狀態
     * @property oldName 改名前的名稱
     * @property newName 新名稱，是空白或與舊名稱相同時不寫入
     */
    @Serializable
    @SerialName("renameItem")
    class RenameItem(
        val kind: Kind,
        val oldName: String,
        val newName: String,
    ) : RepositoryOperation

    /**
     * 計算使用指定付款方式的訂單數
     *
     * @property paymentMethod 付款方式名稱
     */
    @Serializable
    @SerialName("countOrders")
    class CountOrders(val paymentMethod: String) : RepositoryOperation

    /**
     * 以目前保存的付款方式為基底更新名稱與分類，並套用到使用它的訂單
     *
     * @property originalName 原本的名稱
     * @property newName 新名稱，空白時不寫入，已存在時併入它
     * @property flags 更新後的分類
     */
    @Serializable
    @SerialName("applyPaymentMethodEdit")
    class ApplyPaymentMethodEdit(
        val originalName: String,
        val newName: String,
        val flags: ParityPaymentMethodFlags,
    ) : RepositoryOperation

    /**
     * 新增費用項目，值不合法或名稱已被使用時拒絕
     *
     * @property feeItem 要新增的費用項目
     */
    @Serializable
    @SerialName("addFeeItem")
    class AddFeeItem(val feeItem: ParityDataset.FeeItem) : RepositoryOperation

    /**
     * 刪除費用項目，並從訂單來源移除，訂單的費用不變
     *
     * @property name 費用項目的名稱
     */
    @Serializable
    @SerialName("removeFeeItem")
    class RemoveFeeItem(val name: String) : RepositoryOperation

    /**
     * 以目前保存的費用項目為基底更新，改名時一起更新訂單來源與訂單的費用；撞名依 [onCollision] 處理
     *
     * @property originalName 原本的名稱
     * @property edited 更新後的費用項目
     * @property onCollision 新名稱和另一個費用項目撞名時的處理方式
     */
    @Serializable
    @SerialName("updateFeeItem")
    class UpdateFeeItem(
        val originalName: String,
        val edited: ParityDataset.FeeItem,
        val onCollision: FeeItemCollision,
    ) : RepositoryOperation

    /**
     * 以目前保存的訂單來源為基底更新，改名時一起更新訂單；撞名依 [onCollision] 處理
     *
     * @property originalName 原本的名稱
     * @property edited 更新後的訂單來源
     * @property onCollision 新名稱和另一個訂單來源撞名時的處理方式
     */
    @Serializable
    @SerialName("updateOrderSource")
    class UpdateOrderSource(
        val originalName: String,
        val edited: ParityDataset.OrderSource,
        val onCollision: OrderSourceCollision,
    ) : RepositoryOperation

    /**
     * 讓訂單來源接受一個付款方式，兩者不存在時都會新增
     *
     * @property orderSourceName 訂單來源的名稱
     * @property name 付款方式的名稱
     * @property flags 付款方式的分類，只用在新增的付款方式
     */
    @Serializable
    @SerialName("addAcceptedPaymentMethod")
    class AddAcceptedPaymentMethod(
        val orderSourceName: String,
        val name: String,
        val flags: ParityPaymentMethodFlags,
    ) : RepositoryOperation

    /**
     * 對照檔中的主檔種類
     *
     * @property lookupKind 對應的 [LookupKind]
     */
    @Serializable
    enum class Kind(val lookupKind: LookupKind) {
        /** 訂單來源 */
        @SerialName("orderSource")
        ORDER_SOURCE(LookupKind.ORDER_SOURCE),

        /** 商品類別 */
        @SerialName("category")
        CATEGORY(LookupKind.CATEGORY),

        /** 付款方式 */
        @SerialName("paymentMethod")
        PAYMENT_METHOD(LookupKind.PAYMENT_METHOD),

        /** 對帳狀態 */
        @SerialName("reconciliationStatus")
        RECONCILIATION_STATUS(LookupKind.RECONCILIATION_STATUS),
    }

    /**
     * 編輯費用項目時，新名稱和另一個費用項目撞名的處理方式
     *
     * @property policy 對應的 [FeeItemCollisionPolicy]
     */
    @Serializable
    enum class FeeItemCollision(val policy: FeeItemCollisionPolicy) {
        /** 拒絕寫入 */
        @SerialName("refuse")
        REFUSE(FeeItemCollisionPolicy.REFUSE),

        /** 併入既有的項目，保留既有項目的設定 */
        @SerialName("mergeKeepingExisting")
        MERGE_KEEPING_EXISTING(FeeItemCollisionPolicy.MERGE_KEEPING_EXISTING),

        /** 併入既有的項目，改用編輯後的設定 */
        @SerialName("mergeUsingEdited")
        MERGE_USING_EDITED(FeeItemCollisionPolicy.MERGE_USING_EDITED),
    }

    /**
     * 編輯訂單來源時，新名稱和另一個訂單來源撞名的處理方式
     *
     * @property policy 對應的 [OrderSourceCollisionPolicy]
     */
    @Serializable
    enum class OrderSourceCollision(val policy: OrderSourceCollisionPolicy) {
        /** 拒絕寫入 */
        @SerialName("refuse")
        REFUSE(OrderSourceCollisionPolicy.REFUSE),

        /** 併入既有的訂單來源 */
        @SerialName("merge")
        MERGE(OrderSourceCollisionPolicy.MERGE),
    }
}

/**
 * Swift 的列舉編碼成 `{"名稱": {參數}}`，Kotlin 的 sealed 型別是 `{"type": "名稱", 參數}`，這裡在兩者之間轉換
 *
 * @param T 對應的 Kotlin sealed 型別
 * @param serializer [T] 原本的序列化器，讀寫含 `type` 的形式
 */
internal abstract class SwiftEnumSerializer<T : Any>(serializer: KSerializer<T>) :
    JsonTransformingSerializer<T>(serializer) {

    /**
     * 把 Swift 的 `{"名稱": {參數}}` 轉成 `type` 為名稱、其餘欄位為參數的 JSON 物件
     *
     * @param element 只有一個鍵的 JSON 物件，鍵是 Swift 列舉的案例名稱
     * @return 含 `type` 的 JSON 物件，交給原本的序列化器解碼
     */
    override fun transformDeserialize(element: JsonElement): JsonElement {
        val (name, parameters) = element.jsonObject.entries.single()
        return JsonObject(mapOf(DISCRIMINATOR to JsonPrimitive(name)) + parameters.jsonObject)
    }

    /**
     * 把含 `type` 的 JSON 物件轉回 Swift 的 `{"名稱": {參數}}`
     *
     * @param element 含 `type` 的 JSON 物件，`type` 的值是列舉案例的名稱
     * @return 只有一個鍵的 JSON 物件，鍵是列舉案例的名稱，值是其餘的欄位
     */
    override fun transformSerialize(element: JsonElement): JsonElement {
        val name = element.jsonObject
            .getValue(DISCRIMINATOR)
            .jsonPrimitive.content
        return JsonObject(mapOf(name to JsonObject(element.jsonObject - DISCRIMINATOR)))
    }

    /** 轉換用的常數 */
    private companion object {
        /** sealed 型別的判別欄位名稱，與 `Json` 預設的 `classDiscriminator` 相同 */
        const val DISCRIMINATOR = "type"
    }
}

/** 對照檔中 [RepositoryOperation] 的序列化器，以 [SwiftEnumSerializer] 轉換 Swift 的列舉編碼 */
internal object RepositoryOperationSerializer :
    SwiftEnumSerializer<RepositoryOperation>(RepositoryOperation.serializer())
