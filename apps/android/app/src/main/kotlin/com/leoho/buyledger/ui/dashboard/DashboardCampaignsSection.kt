package com.leoho.buyledger.ui.dashboard

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.dashboard.OngoingCampaignItem
import com.leoho.buyledger.ui.designsystem.BLLabeledProgress
import com.leoho.buyledger.ui.designsystem.BLRowDivider
import com.leoho.buyledger.ui.designsystem.usesStackedLayout
import com.leoho.buyledger.ui.format.currentLocale
import com.leoho.buyledger.ui.format.formatCount
import com.leoho.buyledger.ui.format.formatProgress
import com.leoho.buyledger.ui.format.formatTwd
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKCard
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 進行中的開團與它們的到貨、收款進度
 *
 * @param campaigns 進行中的開團，至少一個
 * @param onSelect 使用者選了一個開團，參數是開團名稱
 * @param modifier 套用在整個區塊的 modifier
 */
@Composable
internal fun DashboardCampaignsSection(
    campaigns: List<OngoingCampaignItem>,
    onSelect: (String) -> Unit,
    modifier: Modifier = Modifier,
) {
    Column(modifier, verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12)) {
        Text(
            text = stringResource(R.string.dashboard_overview_label_active_campaigns),
            modifier = Modifier.semantics { heading() },
            color = LKTheme.colors.textPrimary,
            style = LKTheme.typography.headline,
        )
        LKCard(Modifier.fillMaxWidth(), flush = true) {
            campaigns.forEachIndexed { index, campaign ->
                CampaignRow(campaign, onClick = { onSelect(campaign.name) })
                if (index < campaigns.lastIndex) BLRowDivider(startIndent = LKSpacing.spacing16)
            }
        }
    }
}

/**
 * 一個開團，整列可以點擊
 *
 * @param campaign 要顯示的開團
 * @param onClick 使用者點了這一列
 */
@Composable
private fun CampaignRow(campaign: OngoingCampaignItem, onClick: () -> Unit) {
    val locale = currentLocale
    val summary = pluralStringResource(
        R.plurals.dashboard_overview_label_campaign_order_summary,
        campaign.orderCount,
        formatCount(campaign.orderCount),
        formatTwd(campaign.receivables, locale),
    )
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clickable(role = Role.Button, onClick = onClick)
            .padding(horizontal = LKSpacing.spacing16, vertical = LKSpacing.spacing12),
        verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
    ) {
        if (usesStackedLayout()) {
            CampaignTexts(campaign.name, summary)
        } else {
            Row(horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8)) {
                CampaignTexts(campaign.name, summary, Modifier.weight(1f).alignByBaseline(), Modifier.alignByBaseline())
            }
        }
        BLLabeledProgress(
            label = stringResource(R.string.campaigns_list_label_arrived),
            value = formatProgress(campaign.arrivedCount, campaign.expectedArrivalCount),
            progress = campaign.arrivalRatio.toFloat(),
            tint = LKTheme.colors.brand,
        )
        BLLabeledProgress(
            label = stringResource(R.string.orders_detail_label_payment),
            value = formatTwd(campaign.receivedAmount, locale),
            progress = campaign.receivedRatio.toFloat(),
            tint = LKTheme.colors.success,
        )
    }
}

/**
 * 開團名稱與訂單的彙總，由外層決定左右或上下排列
 *
 * @param name 開團名稱
 * @param summary 訂單筆數與應收金額
 * @param nameModifier 套用在名稱的 modifier
 * @param summaryModifier 套用在彙總的 modifier
 */
@Composable
private fun CampaignTexts(
    name: String,
    summary: String,
    nameModifier: Modifier = Modifier,
    summaryModifier: Modifier = Modifier,
) {
    Text(name, nameModifier, color = LKTheme.colors.textPrimary, style = LKTheme.typography.label)
    Text(summary, summaryModifier, color = LKTheme.colors.textSecondary, style = LKTheme.typography.caption)
}

/** 兩個開團的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun DashboardCampaignsSectionPreview() {
    LKTheme { DashboardCampaignsSection(previewOngoingCampaigns, onSelect = {}) }
}
