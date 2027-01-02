package com.leoho.buyledger.ui.campaigns

import androidx.compose.foundation.layout.Box
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.presentation.campaigns.CampaignGrouping
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListContent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListIntent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListState
import com.leoho.buyledger.shared.presentation.campaigns.CampaignSection
import com.leoho.buyledger.shared.presentation.campaigns.CampaignSectionTitle
import com.leoho.buyledger.shared.presentation.campaigns.CampaignSectionTitleKind
import com.leoho.buyledger.shared.presentation.campaigns.CampaignSubgroup
import com.leoho.buyledger.ui.designsystem.BLCenteredContent
import com.leoho.buyledger.ui.designsystem.BLIconButton
import com.leoho.buyledger.ui.designsystem.BLIcons
import com.leoho.buyledger.ui.designsystem.BLLoadFailure
import com.leoho.buyledger.ui.designsystem.BLMenu
import com.leoho.buyledger.ui.designsystem.BLScreen
import com.leoho.buyledger.ui.designsystem.BLToastState
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKEmptyState
import io.github.leoho0722.leokit.components.LKIcons
import io.github.leoho0722.leokit.components.LKMenuItem
import io.github.leoho0722.leokit.components.LKSpinner

/**
 * 開團清單：依日期分組的開團，可以依狀態篩選；讀取中與失敗時仍可以篩選與新增
 *
 * @param state 畫面的狀態；確認框與通知由 [CampaignDialogs] 顯示
 * @param onIntent 送出畫面的意圖
 * @param modifier 外部傳入的 modifier
 * @param toast 底部短暫顯示的訊息
 */
@Composable
fun CampaignListScreen(
    state: CampaignListState,
    onIntent: (CampaignListIntent) -> Unit,
    modifier: Modifier = Modifier,
    toast: BLToastState? = null,
) {
    BLScreen(
        title = stringResource(R.string.orders_detail_title_campaigns),
        modifier = modifier,
        actions = {
            FilterMenu(state.statusFilter, state.grouping, onIntent)
            BLIconButton(
                icon = LKIcons.Plus,
                label = stringResource(R.string.campaigns_list_label_add_campaign),
                onClick = { onIntent(CampaignListIntent.CreateTapped) },
            )
        },
        toast = toast,
    ) { padding ->
        when (val content = state.content) {
            CampaignListContent.Loading -> BLCenteredContent(padding) {
                LKSpinner(contentDescription = stringResource(R.string.common_action_label_loading))
            }

            CampaignListContent.Failed -> BLCenteredContent(padding) {
                BLLoadFailure(
                    title = stringResource(R.string.common_ui_label_unable_load),
                    message = stringResource(R.string.campaigns_list_message_campaigns_load_failed),
                    onRetry = { onIntent(CampaignListIntent.RetryRequested) },
                )
            }

            is CampaignListContent.Loaded -> when {
                !content.hasCampaigns -> BLCenteredContent(padding) {
                    LKEmptyState(
                        title = stringResource(R.string.orders_edit_label_no_campaigns),
                        message = stringResource(R.string.campaigns_list_message_tap_topright),
                        icon = BLIcons.Package,
                    )
                }

                content.sections.isEmpty() -> BLCenteredContent(padding) {
                    LKEmptyState(
                        title = stringResource(R.string.campaigns_list_label_no_matching_campaigns),
                        message = stringResource(R.string.campaigns_list_message_no_campaigns_for_status_filter),
                        icon = BLIcons.Filter,
                    )
                }

                else -> CampaignSectionList(
                    content = content,
                    isShowingOpenDate = state.grouping == CampaignGrouping.YEAR,
                    contentPadding = padding,
                    onIntent = onIntent,
                )
            }
        }
    }
}

/**
 * 篩選與分組的選單；有狀態篩選時圖示是實心的
 *
 * @param statusFilter 目前的狀態篩選；全部時為 `null`
 * @param grouping 目前的分組方式
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun FilterMenu(
    statusFilter: CampaignStatus?,
    grouping: CampaignGrouping,
    onIntent: (CampaignListIntent) -> Unit,
) {
    var isExpanded by remember { mutableStateOf(false) }
    Box {
        BLIconButton(
            icon = if (statusFilter == null) BLIcons.Filter else BLIcons.FilterFilled,
            label = stringResource(R.string.orders_list_label_filter_group),
            onClick = { isExpanded = true },
        )
        BLMenu(
            isExpanded = isExpanded,
            items = buildList {
                add(LKMenuItem.Group(stringResource(R.string.campaigns_list_label_campaign_status)))
                (listOf<CampaignStatus?>(null) + CampaignStatus.entries).forEach { status ->
                    add(
                        LKMenuItem.Action(
                            label = stringResource(status?.titleId ?: R.string.common_action_label_all),
                            onSelect = { onIntent(CampaignListIntent.StatusFilterSelected(status)) },
                            isChecked = status == statusFilter,
                        ),
                    )
                }
                add(LKMenuItem.Separator)
                add(LKMenuItem.Group(stringResource(R.string.campaigns_list_label_group)))
                CampaignGrouping.entries.forEach { option ->
                    add(
                        LKMenuItem.Action(
                            label = stringResource(option.titleId),
                            onSelect = { onIntent(CampaignListIntent.GroupingSelected(option)) },
                            isChecked = option == grouping,
                        ),
                    )
                }
            },
            onClose = { isExpanded = false },
        )
    }
}

/**
 * 建立預覽使用的狀態
 *
 * @param content 要顯示的內容
 * @param grouping 分組方式
 * @return 沒有篩選與通知的狀態
 */
private fun previewState(content: CampaignListContent, grouping: CampaignGrouping = CampaignGrouping.DAY) =
    CampaignListState(
        content = content,
        statusFilter = null,
        grouping = grouping,
        deletionCandidate = null,
        notice = null,
        reminderFeedback = null,
    )

/** 預覽使用的清單內容，按年分組而且訂單沒有讀到 */
private val previewContent = CampaignListContent.Loaded(
    referenceEpochMillis = 0,
    timeZoneId = "UTC",
    hasCampaigns = true,
    isOrderReadFailed = true,
    sections = listOf(
        CampaignSection(
            title = CampaignSectionTitle(CampaignSectionTitleKind.YEAR, dateEpochMillis = 0),
            subgroups = listOf(
                CampaignSubgroup(
                    title = CampaignSectionTitle(CampaignSectionTitleKind.MONTH, dateEpochMillis = 0),
                    campaigns = listOf(
                        previewCampaign,
                        previewCampaign.copy(id = "CMP-2", name = "三月日本團", isSettled = true),
                    ),
                ),
            ),
        ),
    ),
)

/** 有開團的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun CampaignListScreenPreview() {
    LKTheme { CampaignListScreen(previewState(previewContent, CampaignGrouping.YEAR), onIntent = {}) }
}

/** 沒有開團的預覽 */
@PreviewLightDark
@Composable
internal fun CampaignListScreenEmptyPreview() {
    LKTheme {
        CampaignListScreen(
            state = previewState(previewContent.copy(hasCampaigns = false, sections = emptyList())),
            onIntent = {},
        )
    }
}

/** 讀取失敗的預覽 */
@PreviewLightDark
@Composable
internal fun CampaignListScreenFailedPreview() {
    LKTheme { CampaignListScreen(previewState(CampaignListContent.Failed), onIntent = {}) }
}
