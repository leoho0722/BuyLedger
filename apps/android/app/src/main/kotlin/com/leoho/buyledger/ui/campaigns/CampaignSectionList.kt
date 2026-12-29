package com.leoho.buyledger.ui.campaigns

import androidx.compose.foundation.combinedClickable
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.CustomAccessibilityAction
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.customActions
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListContent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListIntent
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListItem
import com.leoho.buyledger.shared.presentation.campaigns.CampaignSectionTitle
import com.leoho.buyledger.shared.presentation.campaigns.CampaignSectionTitleKind
import com.leoho.buyledger.ui.components.BLTestTags
import com.leoho.buyledger.ui.designsystem.BLFormSection
import com.leoho.buyledger.ui.designsystem.BLIcons
import com.leoho.buyledger.ui.designsystem.BLMenu
import com.leoho.buyledger.ui.designsystem.BLRowDivider
import com.leoho.buyledger.ui.designsystem.cardRow
import com.leoho.buyledger.ui.format.DateStyle
import com.leoho.buyledger.ui.format.DaySectionTitle
import com.leoho.buyledger.ui.format.currentLocale
import com.leoho.buyledger.ui.format.daySectionTitle
import com.leoho.buyledger.ui.format.formatDate
import com.leoho.buyledger.ui.format.zoneIdOrNull
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKMenuItem
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing
import java.time.ZoneId

/**
 * 依日期分區段的開團，每個子群組是一張卡片；訂單沒有讀到時最上方說明並提供重試
 *
 * @param content 區段與標題依據的時間
 * @param isShowingOpenDate 是否在每一列顯示開團日期，按年分組時標題看不出日期
 * @param contentPadding 避開標題列與系統列的距離
 * @param onIntent 送出畫面的意圖
 */
@Composable
internal fun CampaignSectionList(
    content: CampaignListContent.Loaded,
    isShowingOpenDate: Boolean,
    contentPadding: PaddingValues,
    onIntent: (CampaignListIntent) -> Unit,
) {
    val timeZone = remember(content.timeZoneId) { zoneIdOrNull(content.timeZoneId) }
    val locale = currentLocale
    val columnModifier = Modifier
        .widthIn(max = LKSize.contentMax)
        .fillMaxWidth()
        .padding(horizontal = LKSpacing.spacing16)
    LazyColumn(
        modifier = Modifier.fillMaxSize(),
        contentPadding = contentPadding,
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        if (content.isOrderReadFailed) {
            item(key = "ordersFailure") {
                BLFormSection(modifier = columnModifier.padding(top = LKSpacing.spacing16)) {
                    CampaignOrdersFailure(onRetry = { onIntent(CampaignListIntent.RetryRequested) })
                }
            }
        }
        content.sections.forEach { section ->
            item(key = "section/${section.title.dateEpochMillis}") {
                SectionTitle(sectionTitleText(section.title, content.referenceEpochMillis, timeZone), columnModifier)
            }
            section.subgroups.forEach { subgroup ->
                val campaigns = subgroup.campaigns
                subgroup.title?.let { title ->
                    item(key = "subgroup/${title.dateEpochMillis}") {
                        SubgroupTitle(sectionTitleText(title, content.referenceEpochMillis, timeZone), columnModifier)
                    }
                }
                itemsIndexed(campaigns, key = { _, campaign -> "campaign/${campaign.id}" }) { index, campaign ->
                    Column(columnModifier.cardRow(index, campaigns.lastIndex)) {
                        CampaignListRow(
                            campaign = campaign,
                            openDateText = if (isShowingOpenDate) {
                                formatDate(campaign.openDateEpochMillis, DateStyle.SHORT_DATE_WEEKDAY, timeZone, locale)
                            } else {
                                null
                            },
                            onIntent = onIntent,
                        )
                        if (index < campaigns.lastIndex) BLRowDivider(startIndent = LKSpacing.spacing16)
                    }
                }
            }
        }
        item(key = "bottom") { Spacer(Modifier.height(LKSpacing.spacing16)) }
    }
}

/**
 * 可以點選的一列；長按開啟編輯與刪除的選單，輔助功能的動作裡也有同樣的兩項
 *
 * @param campaign 要顯示的開團
 * @param openDateText 開團日期；不顯示時為 `null`
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun CampaignListRow(
    campaign: CampaignListItem,
    openDateText: String?,
    onIntent: (CampaignListIntent) -> Unit,
) {
    var isMenuOpen by remember { mutableStateOf(false) }
    val editLabel = stringResource(R.string.common_action_button_edit)
    val deleteLabel = stringResource(R.string.common_action_button_delete)
    val edit = { onIntent(CampaignListIntent.EditRequested(campaign.id)) }
    val delete = { onIntent(CampaignListIntent.DeleteRequested(campaign.id)) }
    Box {
        CampaignRow(
            campaign = campaign,
            openDateText = openDateText,
            modifier = Modifier
                .testTag(BLTestTags.campaign(campaign.id))
                .semantics { customActions = listOf(menuAction(editLabel, edit), menuAction(deleteLabel, delete)) }
                .combinedClickable(
                    role = Role.Button,
                    onLongClickLabel = stringResource(R.string.common_action_label_more),
                    onLongClick = { isMenuOpen = true },
                    onClick = { onIntent(CampaignListIntent.CampaignSelected(campaign.id)) },
                ),
        )
        BLMenu(
            isExpanded = isMenuOpen,
            items = listOf(
                LKMenuItem.Action(label = editLabel, onSelect = edit, icon = BLIcons.Pencil),
                LKMenuItem.Action(label = deleteLabel, onSelect = delete, icon = BLIcons.Trash, isDanger = true),
            ),
            onClose = { isMenuOpen = false },
        )
    }
}

/**
 * 把選單的一項提供給輔助功能，不必長按
 *
 * @param label 動作的名稱
 * @param action 要執行的動作
 * @return 輔助功能的動作
 */
private fun menuAction(label: String, action: () -> Unit) = CustomAccessibilityAction(label) {
    action()
    true
}

/**
 * 區段的標題
 *
 * @param text 已經格式化的日期
 * @param modifier 套用在標題的 modifier
 */
@Composable
private fun SectionTitle(text: String, modifier: Modifier) {
    Text(
        text = text,
        modifier = modifier.padding(top = LKSpacing.spacing16, bottom = LKSpacing.spacing8).semantics { heading() },
        color = LKTheme.colors.textPrimary,
        style = LKTheme.typography.label,
    )
}

/**
 * 子群組的標題
 *
 * @param text 已經格式化的日期
 * @param modifier 套用在標題的 modifier
 */
@Composable
private fun SubgroupTitle(text: String, modifier: Modifier) {
    Text(
        text = text,
        modifier = modifier.padding(vertical = LKSpacing.spacing8).semantics { heading() },
        color = LKTheme.colors.textSecondary,
        style = LKTheme.typography.labelSm,
    )
}

/**
 * 標題顯示的日期，今天與昨天使用相對的說法
 *
 * @param title 標題的單位與日期
 * @param nowEpochMillis 判斷今天與昨天的時間 (Unix 毫秒)
 * @param timeZone 判定日期的時區；系統不認得時為 `null`
 * @return 顯示的文字；沒有時區時為「—」
 */
@Composable
private fun sectionTitleText(
    title: CampaignSectionTitle,
    nowEpochMillis: Long,
    timeZone: ZoneId?,
): String {
    val locale = currentLocale
    return when (title.kind) {
        CampaignSectionTitleKind.DAY -> when (
            val day = daySectionTitle(title.dateEpochMillis, nowEpochMillis, timeZone, locale)
        ) {
            DaySectionTitle.Today -> stringResource(R.string.common_date_today)
            DaySectionTitle.Yesterday -> stringResource(R.string.common_date_yesterday)
            is DaySectionTitle.Day -> day.text
        }

        CampaignSectionTitleKind.YEAR_MONTH ->
            formatDate(title.dateEpochMillis, DateStyle.YEAR_MONTH_TITLE, timeZone, locale)

        CampaignSectionTitleKind.YEAR -> formatDate(title.dateEpochMillis, DateStyle.YEAR_TITLE, timeZone, locale)

        CampaignSectionTitleKind.MONTH -> formatDate(title.dateEpochMillis, DateStyle.MONTH_TITLE, timeZone, locale)
    }
}
