package com.leoho.buyledger.ui.campaigns

import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.wrapContentWidth
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.PaymentReceiptStatus
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailContent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailFigures
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailIntent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDetailState
import com.leoho.buyledger.shared.presentation.campaigns.CampaignDistributionItem
import com.leoho.buyledger.shared.presentation.campaigns.CampaignOrderItem
import com.leoho.buyledger.shared.presentation.campaigns.CampaignSettlement
import com.leoho.buyledger.ui.designsystem.BLCenteredContent
import com.leoho.buyledger.ui.designsystem.BLFormSection
import com.leoho.buyledger.ui.designsystem.BLIconButton
import com.leoho.buyledger.ui.designsystem.BLIcons
import com.leoho.buyledger.ui.designsystem.BLLoadFailure
import com.leoho.buyledger.ui.designsystem.BLMenu
import com.leoho.buyledger.ui.designsystem.BLScreen
import com.leoho.buyledger.ui.designsystem.BLScreenLeading
import com.leoho.buyledger.ui.designsystem.BLToastState
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKMenuItem
import io.github.leoho0722.leokit.components.LKSpinner
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing
import java.time.ZoneId
import java.time.ZoneOffset

/**
 * 開團詳情：開團資訊、結團結算與客戶分貨
 *
 * @param state 畫面的狀態；確認框與通知由 [CampaignDialogs] 顯示
 * @param timeZone 顯示日期的時區
 * @param onIntent 送出畫面的意圖
 * @param onBack 回到開團清單
 * @param modifier 外部傳入的 modifier
 * @param toast 底部短暫顯示的訊息
 */
@Composable
fun CampaignDetailScreen(
    state: CampaignDetailState,
    timeZone: ZoneId,
    onIntent: (CampaignDetailIntent) -> Unit,
    onBack: () -> Unit,
    modifier: Modifier = Modifier,
    toast: BLToastState? = null,
) {
    val content = state.content
    BLScreen(
        title = stringResource(R.string.orders_general_label_campaign_details),
        modifier = modifier,
        leading = BLScreenLeading.Back(onBack),
        actions = {
            if (content is CampaignDetailContent.Loaded) MoreMenu(content, state.isWriting, onIntent)
        },
        toast = toast,
    ) { padding ->
        when (content) {
            // 開團已經不存在時也停在這裡，等 Store 要求關閉
            CampaignDetailContent.Loading -> BLCenteredContent(padding) {
                LKSpinner(contentDescription = stringResource(R.string.common_action_label_loading))
            }

            CampaignDetailContent.Failed -> BLCenteredContent(padding) {
                BLLoadFailure(
                    title = stringResource(R.string.common_ui_label_unable_load),
                    message = stringResource(R.string.campaigns_list_message_campaigns_load_failed),
                    onRetry = { onIntent(CampaignDetailIntent.RetryRequested) },
                )
            }

            is CampaignDetailContent.Loaded -> DetailSections(
                content = content,
                isShowingUnpaidOnly = state.isShowingUnpaidOnly,
                timeZone = timeZone,
                contentPadding = padding,
                onIntent = onIntent,
            )
        }
    }
}

/**
 * 由上而下的區段
 *
 * 訂單沒有讀到時，有上次的數字就另外用一個區段說明，數字照常顯示；從來沒有讀到時，結算只剩下說明，也沒有分貨
 *
 * @param content 開團的內容
 * @param isShowingUnpaidOnly 分貨是否只看未收款
 * @param timeZone 顯示日期的時區
 * @param contentPadding 避開標題列與系統列的距離
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun DetailSections(
    content: CampaignDetailContent.Loaded,
    isShowingUnpaidOnly: Boolean,
    timeZone: ZoneId,
    contentPadding: PaddingValues,
    onIntent: (CampaignDetailIntent) -> Unit,
) {
    val figures = content.figures
    val retry = { onIntent(CampaignDetailIntent.RetryRequested) }
    Column(
        modifier = Modifier
            .fillMaxSize()
            .verticalScroll(rememberScrollState())
            .padding(contentPadding)
            .wrapContentWidth(Alignment.CenterHorizontally)
            .widthIn(max = LKSize.contentMax)
            .fillMaxWidth()
            .padding(start = LKSpacing.spacing16, end = LKSpacing.spacing16, bottom = LKSpacing.spacing16),
    ) {
        CampaignInformationSection(content, timeZone)
        if (figures != null) {
            if (content.isOrderReadFailed) {
                BLFormSection(modifier = Modifier.padding(top = LKSpacing.spacing16)) { CampaignOrdersFailure(retry) }
            }
            CampaignSettlementSection(figures.settlement)
            CampaignDistributionSection(
                customers = figures.distribution,
                isShowingUnpaidOnly = isShowingUnpaidOnly,
                onIntent = onIntent,
            )
        } else {
            BLFormSection(title = stringResource(R.string.campaigns_detail_label_campaign_settlement)) {
                CampaignOrdersFailure(retry)
            }
        }
    }
}

/**
 * 編輯、變更狀態、結團與刪除的選單；寫入中只能編輯
 *
 * @param content 開團的內容
 * @param isWriting 狀態、結團或刪除是否寫入中
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun MoreMenu(
    content: CampaignDetailContent.Loaded,
    isWriting: Boolean,
    onIntent: (CampaignDetailIntent) -> Unit,
) {
    var isExpanded by remember { mutableStateOf(false) }
    Box {
        BLIconButton(
            icon = BLIcons.MoreVert,
            label = stringResource(R.string.common_action_label_more),
            onClick = { isExpanded = true },
        )
        BLMenu(
            isExpanded = isExpanded,
            items = buildList {
                add(
                    LKMenuItem.Action(
                        label = stringResource(R.string.campaigns_list_label_edit_campaign),
                        onSelect = { onIntent(CampaignDetailIntent.EditTapped) },
                        icon = BLIcons.Pencil,
                    ),
                )
                add(LKMenuItem.Group(stringResource(R.string.orders_list_label_status)))
                CampaignStatus.entries.forEach { status ->
                    val isCurrent = status == content.status
                    add(
                        LKMenuItem.Action(
                            label = stringResource(status.titleId),
                            onSelect = { if (!isCurrent) onIntent(CampaignDetailIntent.StatusSelected(status)) },
                            isChecked = isCurrent,
                            isEnabled = !isWriting,
                        ),
                    )
                }
                add(LKMenuItem.Separator)
                add(
                    LKMenuItem.Action(
                        label = stringResource(
                            if (content.isSettled) {
                                R.string.campaigns_list_label_settled
                            } else {
                                R.string.campaigns_detail_label_campaign_settlement
                            },
                        ),
                        onSelect = { onIntent(CampaignDetailIntent.SettleTapped) },
                        icon = BLIcons.Settle,
                        isEnabled = !content.isSettled && !isWriting,
                    ),
                )
                add(LKMenuItem.Separator)
                add(
                    LKMenuItem.Action(
                        label = stringResource(R.string.orders_general_label_delete_campaign),
                        onSelect = { onIntent(CampaignDetailIntent.DeleteTapped) },
                        icon = BLIcons.Trash,
                        isDanger = true,
                        isEnabled = !isWriting,
                    ),
                )
            },
            onClose = { isExpanded = false },
        )
    }
}

/** 預覽使用的彙總 */
internal val previewFigures = CampaignDetailFigures(
    settlement = CampaignSettlement(
        receivables = "16780",
        receivedAmount = "11800",
        outstandingAmount = "4980",
        receivedRatio = 0.7032,
        totalCost = "12430",
        profit = "4350",
        margin = "0.2592",
        arrivedCount = 1,
        expectedArrivalCount = 3,
        arrivalRatio = 0.33,
    ),
    distribution = listOf(
        CampaignDistributionItem(
            customerName = "Mika 周",
            totalQuantity = 2,
            totalAmount = "4980",
            isFullyReceived = false,
            orders = listOf(
                CampaignOrderItem(
                    orderId = "BL-1",
                    displayId = "BL-1",
                    itemSummary = "保濕精華",
                    chargedAmount = "4980",
                    receiptStatus = PaymentReceiptStatus.PENDING,
                ),
            ),
        ),
        CampaignDistributionItem(
            customerName = "王小明",
            totalQuantity = 1,
            totalAmount = "11800",
            isFullyReceived = true,
            orders = emptyList(),
        ),
    ),
)

/** 預覽使用的內容 */
private val previewContent = CampaignDetailContent.Loaded(
    name = "四月韓國團",
    status = CampaignStatus.ONGOING,
    isSettled = false,
    openDateEpochMillis = 0,
    closeDateEpochMillis = 604_800_000,
    settledDateEpochMillis = null,
    notes = "美妝與服飾為主，集運倉收滿即出。",
    reminderEpochMillis = 637_200_000,
    isOrderReadFailed = false,
    figures = previewFigures,
)

/**
 * 建立預覽使用的狀態
 *
 * @param content 要顯示的內容
 * @return 沒有確認框與通知的狀態
 */
private fun previewState(content: CampaignDetailContent) = CampaignDetailState(
    content = content,
    isShowingUnpaidOnly = false,
    confirmation = null,
    isWriting = false,
    notice = null,
)

/** 有彙總的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun CampaignDetailScreenPreview() {
    LKTheme { CampaignDetailScreen(previewState(previewContent), ZoneOffset.UTC, onIntent = {}, onBack = {}) }
}

/** 從來沒有讀到訂單的預覽 */
@PreviewLightDark
@Composable
internal fun CampaignDetailScreenOrdersFailedPreview() {
    LKTheme {
        CampaignDetailScreen(
            state = previewState(previewContent.copy(isOrderReadFailed = true, figures = null)),
            timeZone = ZoneOffset.UTC,
            onIntent = {},
            onBack = {},
        )
    }
}

/** 讀取失敗的預覽 */
@PreviewLightDark
@Composable
internal fun CampaignDetailScreenFailedPreview() {
    LKTheme {
        CampaignDetailScreen(previewState(CampaignDetailContent.Failed), ZoneOffset.UTC, onIntent = {}, onBack = {})
    }
}
