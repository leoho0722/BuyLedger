package com.leoho.buyledger.ui.lookups

import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.lookups.paymentmethods.PaymentMethodManagementContent
import com.leoho.buyledger.shared.presentation.lookups.paymentmethods.PaymentMethodManagementIntent
import com.leoho.buyledger.shared.presentation.lookups.paymentmethods.PaymentMethodManagementState
import com.leoho.buyledger.shared.presentation.lookups.paymentmethods.PaymentMethodRow
import io.github.leoho0722.leokit.LKTheme

/**
 * 付款方式的清單、新增、編輯與更正確認
 *
 * @param state 要顯示的內容
 * @param onIntent 送出畫面的意圖
 * @param onBack 回到更多
 * @param modifier 外部傳入的 modifier
 */
@Composable
fun PaymentMethodsScreen(
    state: PaymentMethodManagementState,
    onIntent: (PaymentMethodManagementIntent) -> Unit,
    onBack: () -> Unit,
    modifier: Modifier = Modifier,
) {
    LookupListScreen(
        kind = LookupListKind.PAYMENT_METHOD,
        content = state.content.toListContent(
            cardlessLabel = stringResource(R.string.orders_detail_label_cardless),
            bankTransferLabel = stringResource(R.string.orders_edit_label_bank_transfer),
        ),
        onAdd = { onIntent(PaymentMethodManagementIntent.AddTapped) },
        onEdit = { onIntent(PaymentMethodManagementIntent.EditTapped(it)) },
        onDelete = { onIntent(PaymentMethodManagementIntent.DeleteTapped(it)) },
        onBack = onBack,
        modifier = modifier,
        guide = stringResource(R.string.orders_lookup_message_payment_method_guide),
    )
    LookupPresentations(
        isFormPresented = state.form != null,
        deletionCandidate = state.deletionCandidate,
        noticeMessage = state.notice?.let { stringResource(it.messageId) },
        onDeleteConfirm = { onIntent(PaymentMethodManagementIntent.DeleteConfirmed) },
        onDeleteCancel = { onIntent(PaymentMethodManagementIntent.DeleteCancelled) },
        onNoticeDismiss = { onIntent(PaymentMethodManagementIntent.NoticeDismissed) },
    ) {
        PaymentMethodFormSheet(state.form, onIntent)
    }
}

/**
 * 換成清單骨架顯示的內容
 *
 * @receiver Store 目前的內容
 * @param cardlessLabel 無卡分類的名稱
 * @param bankTransferLabel 銀行匯款分類的名稱
 * @return 每一列是名稱與分類的清單
 */
private fun PaymentMethodManagementContent.toListContent(
    cardlessLabel: String,
    bankTransferLabel: String,
): LookupListContent = LookupListContent(
    items = if (this is PaymentMethodManagementContent.Loaded) {
        items.map { item ->
            LookupRowItem(
                name = item.name,
                badges = listOfNotNull(
                    cardlessLabel.takeIf { item.isCardless },
                    bankTransferLabel.takeIf { item.isBankTransfer },
                ),
            )
        }
    } else {
        emptyList()
    },
    hasLoaded = this is PaymentMethodManagementContent.Loaded,
    hasLoadFailed = hasLoadFailed,
)

/** 有分類的付款方式的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun PaymentMethodsScreenPreview() {
    LKTheme {
        PaymentMethodsScreen(
            state = PaymentMethodManagementState(
                content = PaymentMethodManagementContent.Loaded(
                    items = listOf(
                        PaymentMethodRow("信用卡", isCardless = false, isBankTransfer = false),
                        PaymentMethodRow("銀行轉帳", isCardless = false, isBankTransfer = true),
                        PaymentMethodRow("無卡", isCardless = true, isBankTransfer = false),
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
