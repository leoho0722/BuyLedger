package com.leoho.buyledger.ui.orders.list

import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailContent
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailNotice
import com.leoho.buyledger.shared.presentation.orderdetail.OrderDetailState
import com.leoho.buyledger.shared.presentation.orderlist.OrderListDatePeriod
import com.leoho.buyledger.shared.presentation.orderlist.OrderListDeleteConfirmation
import com.leoho.buyledger.shared.presentation.orderlist.OrderListFilterOptions
import com.leoho.buyledger.shared.presentation.orderlist.OrderListFilterSheet
import com.leoho.buyledger.shared.presentation.orderlist.OrderListLoadState
import com.leoho.buyledger.shared.presentation.orderlist.OrderListNotice
import com.leoho.buyledger.shared.presentation.orderlist.OrderListState
import com.leoho.buyledger.ui.orders.detail.previewOrderDetail
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertNull

/** 測試清單與詳情同時有幾件事要顯示時，先顯示哪一個確認框或通知 */
class OrdersDialogTest {

    /** 每一種都要顯示的清單 */
    private val busyList = makeList(
        deleteConfirmation = OrderListDeleteConfirmation(orderId = "BL-2604-017", customerName = "Mika 周"),
        notice = OrderListNotice.DELETE_FAILED,
        isAISummaryDisabledAlertShown = true,
    )

    /** 要確認刪除，也有通知的詳情 */
    private val busyDetail = makeDetail(isConfirmingDeletion = true, notice = OrderDetailNotice.CHANGED_ELSEWHERE)

    /** 驗證依序處理時，確認框先於通知，詳情的通知先於清單的通知 */
    @Test
    fun ordersDialog_全部都要顯示_依固定的順序() {
        // Given
        val closedNotice = OrderDetailNotice.REMOVED_ELSEWHERE
        val notice = OrderListNotice.DELETE_FAILED
        val alertingList = makeList(notice = notice, isAISummaryDisabledAlertShown = true)
        val notifyingDetail = makeDetail(notice = OrderDetailNotice.CHANGED_ELSEWHERE)

        // When
        val dialogs = listOf(
            ordersDialog(busyList, busyDetail, closedNotice),
            ordersDialog(alertingList, busyDetail, closedNotice),
            ordersDialog(alertingList, notifyingDetail, closedNotice),
            ordersDialog(makeList(notice = notice), notifyingDetail, closedNotice),
            ordersDialog(makeList(notice = notice), detail = null, closedNotice),
            ordersDialog(makeList(notice = notice), detail = null, closedDetailNotice = null),
            ordersDialog(makeList(), detail = null, closedDetailNotice = null),
        )

        // Then
        val expected = listOf(
            OrdersDialog.ListDeletion("Mika 周"),
            OrdersDialog.DetailDeletion(previewOrderDetail.customerName),
            OrdersDialog.AISummaryDisabled,
            OrdersDialog.DetailNotice(OrderDetailNotice.CHANGED_ELSEWHERE),
            OrdersDialog.ClosedDetailNotice(closedNotice),
            OrdersDialog.ListNotice(notice),
            null,
        )
        assertEquals(expected, dialogs)
    }

    /** 驗證篩選面板開著時不在它上面疊其他確認框，等它關閉才顯示 */
    @Test
    fun ordersDialog_篩選面板開著_等面板關閉() {
        // Given
        val list = makeList(filterSheet = previewFilterSheet(), notice = OrderListNotice.DELETE_FAILED)

        // When
        val dialog = ordersDialog(list, busyDetail, OrderDetailNotice.REMOVED_ELSEWHERE)

        // Then
        assertNull(dialog)
    }

    /** 驗證詳情正在關閉時不顯示它的通知，原因由清單顯示，同一件事才不會出現兩次 */
    @Test
    fun ordersDialog_詳情正在關閉_顯示關閉的原因() {
        // Given
        val detail = makeDetail(notice = OrderDetailNotice.REMOVED_ELSEWHERE, isClosing = true)

        // When
        val beforeHandover = ordersDialog(makeList(), detail, closedDetailNotice = null)
        val afterHandover = ordersDialog(makeList(), detail, OrderDetailNotice.REMOVED_ELSEWHERE)

        // Then
        assertNull(beforeHandover)
        assertEquals(OrdersDialog.ClosedDetailNotice(OrderDetailNotice.REMOVED_ELSEWHERE), afterHandover)
    }

    /** 驗證清單與詳情的同一種失敗使用相同的說明，不同的失敗說明也不同 */
    @Test
    fun messageId_清單與詳情的通知_同一種失敗的說明相同() {
        // Given
        val pairs = listOf(
            OrderListNotice.STATUS_UPDATE_FAILED to OrderDetailNotice.STATUS_UPDATE_FAILED,
            OrderListNotice.DELETE_FAILED to OrderDetailNotice.DELETE_FAILED,
            OrderListNotice.CHANGED_ELSEWHERE to OrderDetailNotice.CHANGED_ELSEWHERE,
            OrderListNotice.NO_LONGER_EXISTS to OrderDetailNotice.REMOVED_ELSEWHERE,
        )

        // When
        val listMessages = pairs.map { it.first.messageId }
        val detailMessages = pairs.map { it.second.messageId }

        // Then
        assertEquals(listMessages, detailMessages)
        assertEquals(listMessages.distinct(), listMessages)
    }

    /**
     * 建立清單的狀態，沒有指定的都不顯示
     *
     * @param filterSheet 篩選面板
     * @param deleteConfirmation 要確認刪除的訂單
     * @param notice 要告知使用者的事
     * @param isAISummaryDisabledAlertShown 是否提示 AI 摘要還沒啟用
     * @return 已經讀完、沒有訂單的清單
     */
    private fun makeList(
        filterSheet: OrderListFilterSheet? = null,
        deleteConfirmation: OrderListDeleteConfirmation? = null,
        notice: OrderListNotice? = null,
        isAISummaryDisabledAlertShown: Boolean = false,
    ): OrderListState = OrderListState(
        searchText = "",
        statusFilter = null,
        datePeriod = OrderListDatePeriod.ALL,
        selectedCategories = emptySet(),
        selectedPaymentMethod = null,
        loadState = OrderListLoadState.LOADED,
        rows = emptyList(),
        sections = emptyList(),
        timeZoneId = null,
        options = OrderListFilterOptions(),
        isSelecting = false,
        selectedOrderIds = emptySet(),
        isAllSelected = false,
        filterSheet = filterSheet,
        categoryPicker = null,
        deleteConfirmation = deleteConfirmation,
        notice = notice,
        isAISummaryDisabledAlertShown = isAISummaryDisabledAlertShown,
        isFilterResultPending = false,
    )

    /**
     * 建立已經讀到訂單的詳情
     *
     * @param isConfirmingDeletion 是否要確認刪除
     * @param notice 要告知使用者的事
     * @param isClosing 是否正在關閉
     * @return 詳情的狀態
     */
    private fun makeDetail(
        isConfirmingDeletion: Boolean = false,
        notice: OrderDetailNotice? = null,
        isClosing: Boolean = false,
    ): OrderDetailState = OrderDetailState(
        content = OrderDetailContent.Loaded(previewOrderDetail),
        isSaving = false,
        isConfirmingDeletion = isConfirmingDeletion,
        notice = notice,
        isClosing = isClosing,
    )
}
