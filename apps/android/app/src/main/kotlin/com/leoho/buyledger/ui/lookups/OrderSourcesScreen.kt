package com.leoho.buyledger.ui.lookups

import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.lookups.ordersources.OrderSourceManagementContent
import com.leoho.buyledger.shared.presentation.lookups.ordersources.OrderSourceManagementIntent
import com.leoho.buyledger.shared.presentation.lookups.ordersources.OrderSourceManagementState
import io.github.leoho0722.leokit.LKTheme

/**
 * 訂單來源的清單、新增與編輯
 *
 * @param state 要顯示的內容
 * @param onIntent 送出畫面的意圖
 * @param onBack 回到更多
 * @param modifier 外部傳入的 modifier
 */
@Composable
fun OrderSourcesScreen(
    state: OrderSourceManagementState,
    onIntent: (OrderSourceManagementIntent) -> Unit,
    onBack: () -> Unit,
    modifier: Modifier = Modifier,
) {
    LookupListScreen(
        kind = LookupListKind.ORDER_SOURCE,
        content = state.content.toListContent(),
        onAdd = { onIntent(OrderSourceManagementIntent.AddTapped) },
        onEdit = { onIntent(OrderSourceManagementIntent.EditTapped(it)) },
        onDelete = { onIntent(OrderSourceManagementIntent.DeleteTapped(it)) },
        onBack = onBack,
        modifier = modifier,
    )
    LookupPresentations(
        isFormPresented = state.form != null,
        deletionCandidate = state.deletionCandidate,
        noticeMessage = state.notice?.let { stringResource(it.messageId) },
        onDeleteConfirm = { onIntent(OrderSourceManagementIntent.DeleteConfirmed) },
        onDeleteCancel = { onIntent(OrderSourceManagementIntent.DeleteCancelled) },
        onNoticeDismiss = { onIntent(OrderSourceManagementIntent.NoticeDismissed) },
    ) {
        OrderSourceFormSheet(state.form, onIntent)
    }
}

/**
 * 換成清單骨架顯示的內容
 *
 * @receiver Store 目前的內容
 * @return 每一列只有名稱的清單
 */
private fun OrderSourceManagementContent.toListContent(): LookupListContent = LookupListContent(
    items = if (this is OrderSourceManagementContent.Loaded) items.map { LookupRowItem(it) } else emptyList(),
    hasLoaded = this is OrderSourceManagementContent.Loaded,
    hasLoadFailed = hasLoadFailed,
)

/** 有訂單來源的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun OrderSourcesScreenPreview() {
    LKTheme {
        OrderSourcesScreen(
            state = OrderSourceManagementState(
                content = OrderSourceManagementContent.Loaded(
                    items = listOf("蝦皮", "Instagram", "官方網站"),
                    isRefreshFailed = false,
                ),
                form = null,
                deletionCandidate = null,
                notice = null,
            ),
            onIntent = {},
            onBack = {},
        )
    }
}
