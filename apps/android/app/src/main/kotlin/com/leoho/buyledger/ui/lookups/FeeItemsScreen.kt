package com.leoho.buyledger.ui.lookups

import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.presentation.lookups.feeitems.FeeItemManagementContent
import com.leoho.buyledger.shared.presentation.lookups.feeitems.FeeItemManagementIntent
import com.leoho.buyledger.shared.presentation.lookups.feeitems.FeeItemManagementState
import com.leoho.buyledger.shared.presentation.lookups.feeitems.FeeItemRow
import com.leoho.buyledger.ui.format.currentLocale
import com.leoho.buyledger.ui.format.formatPercent
import com.leoho.buyledger.ui.format.formatTwd
import io.github.leoho0722.leokit.LKTheme

/**
 * 費用項目的清單、新增與編輯
 *
 * @param state 要顯示的內容
 * @param onIntent 送出畫面的意圖
 * @param onBack 回到更多
 * @param modifier 外部傳入的 modifier
 */
@Composable
fun FeeItemsScreen(
    state: FeeItemManagementState,
    onIntent: (FeeItemManagementIntent) -> Unit,
    onBack: () -> Unit,
    modifier: Modifier = Modifier,
) {
    LookupListScreen(
        kind = LookupListKind.FEE_ITEM,
        content = state.content.toListContent(),
        onAdd = { onIntent(FeeItemManagementIntent.AddTapped) },
        onEdit = { onIntent(FeeItemManagementIntent.EditTapped(it)) },
        onDelete = { onIntent(FeeItemManagementIntent.DeleteTapped(it)) },
        onBack = onBack,
        modifier = modifier,
    )
    LookupPresentations(
        isFormPresented = state.form != null,
        deletionCandidate = state.deletionCandidate,
        noticeMessage = state.notice?.let { stringResource(it.messageId) },
        onDeleteConfirm = { onIntent(FeeItemManagementIntent.DeleteConfirmed) },
        onDeleteCancel = { onIntent(FeeItemManagementIntent.DeleteCancelled) },
        onNoticeDismiss = { onIntent(FeeItemManagementIntent.NoticeDismissed) },
    ) {
        FeeItemFormSheet(state.form, onIntent)
    }
}

/**
 * 換成清單骨架顯示的內容
 *
 * @receiver Store 目前的內容
 * @return 每一列是名稱、計算方式與預設值的清單
 */
@Composable
private fun FeeItemManagementContent.toListContent(): LookupListContent = LookupListContent(
    items = if (this is FeeItemManagementContent.Loaded) {
        items.map { LookupRowItem(it.name, subtitle = feeItemSubtitle(it)) }
    } else {
        emptyList()
    },
    hasLoaded = this is FeeItemManagementContent.Loaded,
    hasLoadFailed = hasLoadFailed,
)

/**
 * 一列的計算方式與預設值
 *
 * @param item 要顯示的費用項目
 * @return 例如「比例 1.5%」與「固定金額 $30」
 */
@Composable
private fun feeItemSubtitle(item: FeeItemRow): String = when (item.calculation) {
    FeeCalculation.RATE -> stringResource(
        R.string.orders_lookup_label_fee_item_rate_subtitle,
        formatPercent(item.defaultValue, feeValueFractionDigits),
    )

    FeeCalculation.FIXED_AMOUNT -> stringResource(
        R.string.orders_lookup_label_fee_item_fixed_subtitle,
        formatTwd(item.defaultValue, currentLocale),
    )
}

/** 兩種計算方式的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun FeeItemsScreenPreview() {
    LKTheme {
        FeeItemsScreen(
            state = FeeItemManagementState(
                content = FeeItemManagementContent.Loaded(
                    items = listOf(
                        FeeItemRow("刷卡手續費", FeeCalculation.RATE, defaultValue = "0.015"),
                        FeeItemRow("包材費", FeeCalculation.FIXED_AMOUNT, defaultValue = "30"),
                    ),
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
