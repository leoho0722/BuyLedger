package com.leoho.buyledger.ui.insights

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.insights.InsightsCampaignRankItem
import com.leoho.buyledger.shared.presentation.insights.InsightsCategoryItem
import com.leoho.buyledger.ui.designsystem.BLTintedProgress
import com.leoho.buyledger.ui.designsystem.LedgerPalette
import com.leoho.buyledger.ui.designsystem.usesStackedLayout
import com.leoho.buyledger.ui.format.currentLocale
import com.leoho.buyledger.ui.format.formatTwd
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKCard
import io.github.leoho0722.leokit.components.LKIcons
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 類別的獲利排行，由高到低；點擊後到訂單分頁看這個類別
 *
 * @param categories 每個類別的累計獲利；沒有類別時是空清單，顯示說明
 * @param onSelect 使用者選了一個類別，參數是類別名稱
 * @param modifier 套用在整張卡片的 modifier
 */
@Composable
internal fun InsightsCategoryCard(
    categories: List<InsightsCategoryItem>,
    onSelect: (String) -> Unit,
    modifier: Modifier = Modifier,
) {
    val palette = LedgerPalette.current
    // 只用來分辨相鄰的類別，名稱另外以文字顯示
    val tints = listOf(palette.accent, palette.purple, palette.orange, palette.teal, palette.pink)
    RankingCard(stringResource(R.string.insights_chart_label_category_ranking), modifier) {
        if (categories.isEmpty()) {
            Text(
                text = stringResource(R.string.insights_chart_label_no_category_data),
                modifier = Modifier.padding(horizontal = LKSpacing.spacing16),
                color = LKTheme.colors.textSecondary,
                style = LKTheme.typography.footnote,
            )
        }
        categories.forEachIndexed { index, category ->
            RankingRow(
                title = "${index + 1}. ${category.name}",
                profit = category.profit,
                ratio = category.ratio,
                tint = tints[index % tints.size],
                actionLabel = stringResource(R.string.insights_chart_accessibility_view_orders, category.name),
                onClick = { onSelect(category.name) },
                showsChevron = true,
            )
        }
    }
}

/**
 * 開團的毛利排行，由高到低；點擊後看這個開團的詳情
 *
 * @param ranks 有訂單的開團，至少一個
 * @param onSelect 使用者選了一個開團，參數是開團名稱
 * @param modifier 套用在整張卡片的 modifier
 */
@Composable
internal fun InsightsCampaignCard(
    ranks: List<InsightsCampaignRankItem>,
    onSelect: (String) -> Unit,
    modifier: Modifier = Modifier,
) {
    RankingCard(stringResource(R.string.insights_chart_label_campaign_profit_ranking), modifier) {
        ranks.forEach { rank ->
            RankingRow(
                title = "${rank.rank}. ${rank.campaignName}",
                profit = rank.profit,
                ratio = rank.ratio,
                tint = LKTheme.colors.brand,
                actionLabel = stringResource(R.string.insights_chart_accessibility_view_details, rank.campaignName),
                onClick = { onSelect(rank.campaignName) },
                showsChevron = false,
            )
        }
    }
}

/**
 * 排行的卡片；每一列延伸到卡片邊緣，點擊的效果才會填滿整列
 *
 * @param title 卡片的標題
 * @param modifier 套用在整張卡片的 modifier
 * @param rows 由上而下的各列
 */
@Composable
private fun RankingCard(
    title: String,
    modifier: Modifier,
    rows: @Composable () -> Unit,
) {
    LKCard(modifier.fillMaxWidth(), flush = true) {
        Text(
            text = title,
            modifier = Modifier
                .padding(horizontal = LKSpacing.spacing16)
                .padding(top = LKSpacing.spacing16, bottom = LKSpacing.spacing8)
                .semantics { heading() },
            color = LKTheme.colors.textPrimary,
            style = LKTheme.typography.label,
        )
        rows()
        Spacer(Modifier.height(LKSpacing.spacing12))
    }
}

/**
 * 排行的一列，朗讀成一個按鈕，金額以狀態朗讀
 *
 * @param title 名次與名稱
 * @param profit 獲利的正規化十進位字串
 * @param ratio 相對第一名的比例，決定長條的長度
 * @param tint 長條的顏色
 * @param actionLabel 朗讀的點擊結果
 * @param onClick 使用者點了這一列
 * @param showsChevron 金額後面是否顯示箭頭
 */
@Composable
private fun RankingRow(
    title: String,
    profit: String,
    ratio: Double,
    tint: Color,
    actionLabel: String,
    onClick: () -> Unit,
    showsChevron: Boolean,
) {
    val amount = formatTwd(profit, currentLocale)
    Column(
        modifier = Modifier
            .fillMaxWidth()
            .clickable(onClickLabel = actionLabel, role = Role.Button, onClick = onClick)
            .semantics { stateDescription = amount }
            .heightIn(min = LKSize.tapMinAndroid)
            .padding(horizontal = LKSpacing.spacing16, vertical = LKSpacing.spacing8),
        verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4, Alignment.CenterVertically),
    ) {
        if (usesStackedLayout()) {
            Text(title, color = LKTheme.colors.textPrimary, style = LKTheme.typography.label)
            RankingAmount(amount, showsChevron)
        } else {
            Row(horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8)) {
                Text(
                    text = title,
                    modifier = Modifier.weight(1f).alignByBaseline(),
                    color = LKTheme.colors.textPrimary,
                    style = LKTheme.typography.label,
                )
                RankingAmount(amount, showsChevron, Modifier.alignByBaseline())
            }
        }
        BLTintedProgress(ratio.toFloat(), tint)
    }
}

/**
 * 一列的金額與箭頭；金額由整列的狀態朗讀，箭頭只是裝飾
 *
 * @param amount 已經格式化的金額
 * @param showsChevron 是否顯示箭頭
 * @param modifier 套用在整組的 modifier
 */
@Composable
private fun RankingAmount(
    amount: String,
    showsChevron: Boolean,
    modifier: Modifier = Modifier,
) {
    Row(
        modifier = modifier.clearAndSetSemantics {},
        horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        Text(amount, color = LKTheme.colors.textPrimary, style = LKTheme.typography.label)
        if (showsChevron) {
            Icon(
                imageVector = LKIcons.Chevron,
                contentDescription = null,
                modifier = Modifier.size(LKSize.iconSm),
                tint = LKTheme.colors.textSecondary,
            )
        }
    }
}

/** 類別、沒有類別與開團排行的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun InsightsRankingCardsPreview() {
    LKTheme {
        Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing16)) {
            InsightsCategoryCard(previewCategories, onSelect = {})
            InsightsCategoryCard(emptyList(), onSelect = {})
            InsightsCampaignCard(previewCampaignRanks, onSelect = {})
        }
    }
}
