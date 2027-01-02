package com.leoho.buyledger.shared.presentation.orderlist

import com.leoho.buyledger.shared.capabilities.PreferencesRepository
import com.leoho.buyledger.shared.coremodel.NameCollator
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.shared.data.OrderEdits
import com.leoho.buyledger.shared.data.SeenOrder
import com.leoho.buyledger.shared.presentation.Destination
import com.leoho.buyledger.shared.presentation.Next
import com.leoho.buyledger.shared.presentation.orderedit.OrderEditSeed

/**
 * 進入或離開多選模式，離開時清空勾選
 *
 * @return 切換後的狀態
 */
internal fun OrderListState.togglingSelectionMode(): OrderListState {
    val toggled = copy(isSelecting = !isSelecting)
    return if (toggled.isSelecting) toggled else toggled.selecting(emptySet())
}

/**
 * 勾選或取消勾選一筆訂單
 *
 * @param orderId 訂單編號
 * @return 更新勾選的狀態
 */
internal fun OrderListState.togglingSelection(orderId: String): OrderListState {
    val ids = selectedOrderIds
    return selecting(if (orderId in ids) ids - orderId else ids + orderId)
}

/**
 * 把勾選的訂單改成新狀態，並離開多選模式
 *
 * 狀態本來就相同的訂單不寫入；已合併不能這樣設定，選它沒有作用
 *
 * @param status 新的狀態
 * @param edits 訂單的寫入
 * @return 有要改的訂單時附上寫入
 */
internal fun OrderListState.changingSelectedStatus(status: OrderStatus, edits: OrderEdits): OrderListNext {
    if (status == OrderStatus.MERGED) return Next(this)
    val changed = inputs.data
        ?.rows
        .orEmpty()
        .filter { it.id in selectedOrderIds && it.status != status }
        .map { SeenOrder(it.id, it.status) }
    val cleared = copy(isSelecting = false).selecting(emptySet())
    if (changed.isEmpty()) return Next(cleared)
    val write = updateOrderStatus(
        edits = edits,
        orders = changed,
        status = status,
        releasedIds = emptyList(),
        key = OrderListEffectKey.BATCH_STATUS_WRITE,
        failureNotice = OrderListNotice.BATCH_STATUS_UPDATE_FAILED,
    )
    return Next(cleared, listOf(write))
}

/**
 * 改一筆訂單的狀態
 *
 * @param orderId 訂單編號
 * @param status 新的狀態
 * @param edits 訂單的寫入
 * @return 訂單存在、狀態不同而且沒有正在寫入時附上寫入
 */
internal fun OrderListState.changingStatus(
    orderId: String,
    status: OrderStatus,
    edits: OrderEdits,
): OrderListNext {
    if (status == OrderStatus.MERGED) return Next(notifying(OrderListNotice.MERGED_STATUS_REJECTED))
    val row = row(orderId)
    val pending = inputs.pendingStatusIds
    if (row == null || row.status == status || orderId in pending) return Next(this)
    val write = updateOrderStatus(
        edits = edits,
        orders = listOf(SeenOrder(orderId, row.status)),
        status = status,
        releasedIds = listOf(orderId),
        key = OrderListEffectKey.STATUS_WRITE,
        failureNotice = OrderListNotice.STATUS_UPDATE_FAILED,
    )
    return Next(copy(inputs = inputs.copy(pendingStatusIds = pending + orderId)), listOf(write))
}

/**
 * 狀態寫入結束：放行同一筆訂單的下一次寫入，需要時通知
 *
 * @param intent 寫入的結果
 * @return 已經不存在的訂單附上輸出
 */
internal fun OrderListState.finishingStatusWrite(intent: StatusWriteFinished): OrderListNext {
    val pending = inputs.pendingStatusIds - intent.releasedOrderIds.toSet()
    return Next(
        copy(inputs = inputs.copy(pendingStatusIds = pending)).notifying(intent.notice),
        outputs = intent.removedOrderIds.map { OrderListOutput.OrderRemoved(it) },
    )
}

/**
 * 開啟另一個畫面，狀態不變
 *
 * @param destination 要開啟的畫面
 * @return 只有輸出的結果
 */
internal fun OrderListState.navigating(destination: Destination): OrderListNext =
    Next(this, outputs = listOf(OrderListOutput.Navigate(destination)))

/**
 * 開啟訂單的編輯表單
 *
 * @param orderId 訂單編號
 * @return 訂單不存在時沒有作用
 */
internal fun OrderListState.editingOrder(orderId: String): OrderListNext =
    if (row(orderId) == null) Next(this) else navigating(Destination.OrderForm(OrderEditSeed.Existing(orderId)))

/**
 * 開啟合併畫面
 *
 * @param orderId 主訂單編號
 * @return 訂單不存在或不能合併時沒有作用
 */
internal fun OrderListState.mergingOrder(orderId: String): OrderListNext =
    if (row(orderId)?.canMerge == true) navigating(Destination.OrderMerge(orderId)) else Next(this)

/**
 * 詢問是否刪除訂單
 *
 * @param orderId 訂單編號
 * @return 訂單不存在、正在刪除或已經在詢問時不變
 */
internal fun OrderListState.askingDeletion(orderId: String): OrderListState {
    val row = row(orderId)
    val isBusy = deleteConfirmation != null || orderId in inputs.pendingDeleteIds
    if (row == null || isBusy) return this
    return copy(deleteConfirmation = OrderListDeleteConfirmation(orderId, row.customerName))
}

/**
 * 使用者確認刪除
 *
 * @param edits 訂單的寫入
 * @return 訂單還在時附上寫入
 */
internal fun OrderListState.deleting(edits: OrderEdits): OrderListNext {
    val orderId = deleteConfirmation?.orderId ?: return Next(this)
    val closed = copy(deleteConfirmation = null)
    if (row(orderId) == null) return Next(closed)
    val pending = closed.inputs.pendingDeleteIds + orderId
    return Next(
        closed.copy(inputs = closed.inputs.copy(pendingDeleteIds = pending)),
        listOf(deleteOrder(edits, orderId)),
    )
}

/**
 * 刪除成功
 *
 * @param orderId 訂單編號
 * @return 放行同一筆訂單並通知父層
 */
internal fun OrderListState.finishingDeletion(orderId: String): OrderListNext =
    Next(releasingDeletion(orderId), outputs = listOf(OrderListOutput.OrderRemoved(orderId)))

/**
 * 刪除失敗
 *
 * @param orderId 訂單編號
 * @return 放行同一筆訂單並告知使用者
 */
internal fun OrderListState.failingDeletion(orderId: String): OrderListState =
    releasingDeletion(orderId).notifying(OrderListNotice.DELETE_FAILED)

/**
 * 以目前列出的訂單產生 AI 摘要
 *
 * @param preferences AI 摘要偏好的來源
 * @param nameCollator 名稱的排序規則
 * @return 還沒讀到訂單時沒有作用
 */
internal fun OrderListState.summarizing(
    preferences: PreferencesRepository,
    nameCollator: NameCollator,
): OrderListNext {
    val data = inputs.data ?: return Next(this)
    val isListed = listedRows(data, data.moment)
    val listed = data.orders.filterIndexed { index, _ -> isListed[index] }
    return Next(this, listOf(prepareAISummary(preferences, listed, selectedCategories, nameCollator)))
}

/**
 * 找出一筆訂單的列，不限目前有沒有列出
 *
 * @param orderId 訂單編號
 * @return 訂單不存在或還沒讀到時為 `null`
 */
private fun OrderListState.row(orderId: String): OrderListRow? = inputs.data?.rows?.firstOrNull { it.id == orderId }

/**
 * 放上通知，取代還沒關閉的舊通知
 *
 * @param notice 要告知的事；`null` 時不變
 * @return 更新通知的狀態
 */
private fun OrderListState.notifying(notice: OrderListNotice?): OrderListState =
    if (notice == null) this else copy(notice = notice)

/**
 * 刪除結束，放行同一筆訂單
 *
 * @param orderId 訂單編號
 * @return 更新過的狀態
 */
private fun OrderListState.releasingDeletion(orderId: String): OrderListState =
    copy(inputs = inputs.copy(pendingDeleteIds = inputs.pendingDeleteIds - orderId))
