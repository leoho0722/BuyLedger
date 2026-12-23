package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.domain.FeeItemCollisionPolicy
import com.leoho.buyledger.shared.domain.LookupKind
import com.leoho.buyledger.shared.domain.OrderSourceCollisionPolicy
import kotlinx.serialization.KSerializer
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable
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

    @Serializable
    @SerialName("fetchOrders")
    data object FetchOrders : RepositoryOperation

    @Serializable
    @SerialName("createOrder")
    class CreateOrder(val order: ParityOrder) : RepositoryOperation

    @Serializable
    @SerialName("saveOrder")
    class SaveOrder(val order: ParityOrder) : RepositoryOperation

    @Serializable
    @SerialName("saveOrders")
    class SaveOrders(val orders: List<ParityOrder>) : RepositoryOperation

    @Serializable
    @SerialName("fetchOrderPhotos")
    class FetchOrderPhotos(val id: String) : RepositoryOperation

    @Serializable
    @SerialName("saveOrderPersistingPhotos")
    class SaveOrderPersistingPhotos(val order: ParityOrder) : RepositoryOperation

    @Serializable
    @SerialName("removeOrder")
    class RemoveOrder(val id: String) : RepositoryOperation

    @Serializable
    @SerialName("mergeOrders")
    class MergeOrders(
        val newOrder: ParityOrder,
        @SerialName("consumedIDs") val consumedIds: List<String>,
    ) : RepositoryOperation

    @Serializable
    @SerialName("fetchCampaigns")
    data object FetchCampaigns : RepositoryOperation

    @Serializable
    @SerialName("saveCampaign")
    class SaveCampaign(val campaign: ParityCampaign) : RepositoryOperation

    @Serializable
    @SerialName("removeCampaign")
    class RemoveCampaign(val id: String, val name: String) : RepositoryOperation

    @Serializable
    @SerialName("renameCampaign")
    class RenameCampaign(val campaign: ParityCampaign, val previousName: String) : RepositoryOperation

    @Serializable
    @SerialName("fetchReminderLinks")
    data object FetchReminderLinks : RepositoryOperation

    @Serializable
    @SerialName("saveReminderLink")
    class SaveReminderLink(val link: ParityDataset.ReminderLink) : RepositoryOperation

    @Serializable
    @SerialName("removeReminderLink")
    class RemoveReminderLink(@SerialName("campaignID") val campaignId: String) : RepositoryOperation

    @Serializable
    @SerialName("fetchCatalog")
    data object FetchCatalog : RepositoryOperation

    @Serializable
    @SerialName("addItem")
    class AddItem(val kind: Kind, val name: String, val flags: ParityPaymentMethodFlags) : RepositoryOperation

    @Serializable
    @SerialName("removeItem")
    class RemoveItem(val kind: Kind, val name: String) : RepositoryOperation

    @Serializable
    @SerialName("renameItem")
    class RenameItem(val kind: Kind, val oldName: String, val newName: String) : RepositoryOperation

    @Serializable
    @SerialName("countOrders")
    class CountOrders(val paymentMethod: String) : RepositoryOperation

    @Serializable
    @SerialName("applyPaymentMethodEdit")
    class ApplyPaymentMethodEdit(
        val originalName: String,
        val newName: String,
        val flags: ParityPaymentMethodFlags,
    ) : RepositoryOperation

    @Serializable
    @SerialName("addFeeItem")
    class AddFeeItem(val feeItem: ParityDataset.FeeItem) : RepositoryOperation

    @Serializable
    @SerialName("removeFeeItem")
    class RemoveFeeItem(val name: String) : RepositoryOperation

    @Serializable
    @SerialName("updateFeeItem")
    class UpdateFeeItem(
        val originalName: String,
        val edited: ParityDataset.FeeItem,
        val onCollision: FeeItemCollision,
    ) : RepositoryOperation

    @Serializable
    @SerialName("updateOrderSource")
    class UpdateOrderSource(
        val originalName: String,
        val edited: ParityDataset.OrderSource,
        val onCollision: OrderSourceCollision,
    ) : RepositoryOperation

    @Serializable
    @SerialName("addAcceptedPaymentMethod")
    class AddAcceptedPaymentMethod(
        val orderSourceName: String,
        val name: String,
        val flags: ParityPaymentMethodFlags,
    ) : RepositoryOperation

    @Serializable
    enum class Kind(val lookupKind: LookupKind) {
        @SerialName("orderSource")
        ORDER_SOURCE(LookupKind.ORDER_SOURCE),

        @SerialName("category")
        CATEGORY(LookupKind.CATEGORY),

        @SerialName("paymentMethod")
        PAYMENT_METHOD(LookupKind.PAYMENT_METHOD),

        @SerialName("reconciliationStatus")
        RECONCILIATION_STATUS(LookupKind.RECONCILIATION_STATUS),
    }

    @Serializable
    enum class FeeItemCollision(val policy: FeeItemCollisionPolicy) {
        @SerialName("refuse")
        REFUSE(FeeItemCollisionPolicy.REFUSE),

        @SerialName("mergeKeepingExisting")
        MERGE_KEEPING_EXISTING(FeeItemCollisionPolicy.MERGE_KEEPING_EXISTING),

        @SerialName("mergeUsingEdited")
        MERGE_USING_EDITED(FeeItemCollisionPolicy.MERGE_USING_EDITED),
    }

    @Serializable
    enum class OrderSourceCollision(val policy: OrderSourceCollisionPolicy) {
        @SerialName("refuse")
        REFUSE(OrderSourceCollisionPolicy.REFUSE),

        @SerialName("merge")
        MERGE(OrderSourceCollisionPolicy.MERGE),
    }
}

/** Swift 的列舉編碼成 `{"名稱": {參數}}`，Kotlin 的 sealed 型別是 `{"type": "名稱", 參數}`，這裡在兩者之間轉換 */
internal abstract class SwiftEnumSerializer<T : Any>(serializer: KSerializer<T>) :
    JsonTransformingSerializer<T>(serializer) {

    override fun transformDeserialize(element: JsonElement): JsonElement {
        val (name, parameters) = element.jsonObject.entries.single()
        return JsonObject(mapOf(DISCRIMINATOR to JsonPrimitive(name)) + parameters.jsonObject)
    }

    override fun transformSerialize(element: JsonElement): JsonElement {
        val name = element.jsonObject.getValue(DISCRIMINATOR).jsonPrimitive.content
        return JsonObject(mapOf(name to JsonObject(element.jsonObject - DISCRIMINATOR)))
    }

    private companion object {
        const val DISCRIMINATOR = "type"
    }
}

internal object RepositoryOperationSerializer :
    SwiftEnumSerializer<RepositoryOperation>(RepositoryOperation.serializer())
