package com.leoho.buyledger.ui.campaigns

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.SemanticsProperties
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.text.AnnotatedString
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListFigures
import com.leoho.buyledger.shared.presentation.campaigns.CampaignListItem
import com.leoho.buyledger.ui.designsystem.BLAmountText
import com.leoho.buyledger.ui.designsystem.BLLabeledProgress
import com.leoho.buyledger.ui.designsystem.LedgerPalette
import com.leoho.buyledger.ui.designsystem.usesStackedLayout
import com.leoho.buyledger.ui.format.UNAVAILABLE_TEXT
import com.leoho.buyledger.ui.format.currentLocale
import com.leoho.buyledger.ui.format.formatCount
import com.leoho.buyledger.ui.format.formatProgress
import com.leoho.buyledger.ui.format.formatTwd
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 清單上的一個開團：名稱與狀態、訂單筆數與應收、到貨與收款的進度
 *
 * @param campaign 要顯示的開團；沒有彙總時以「—」代替，原因與重試在清單最上方
 * @param openDateText 開團日期，只有按年分組時顯示；其他時候為 `null`
 * @param modifier 點擊等行為，涵蓋整列；加上點擊之後整列朗讀成一個元素
 */
@Composable
internal fun CampaignRow(
    campaign: CampaignListItem,
    openDateText: String?,
    modifier: Modifier = Modifier,
) {
    Column(
        modifier = modifier
            .fillMaxWidth()
            .padding(horizontal = LKSpacing.spacing16, vertical = LKSpacing.spacing12),
        verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
    ) {
        if (openDateText != null) {
            Text(openDateText, color = LKTheme.colors.textSecondary, style = LKTheme.typography.caption)
        }
        CampaignTitle(campaign)
        val figures = campaign.figures
        if (figures == null) {
            Text(UNAVAILABLE_TEXT, color = LKTheme.colors.textSecondary, style = LKTheme.typography.subhead)
        } else {
            CampaignFigures(figures)
        }
    }
}

/**
 * 名稱與狀態；標準字級左右並排，大字級上下排列，名稱太長時換行
 *
 * @param campaign 要顯示的開團
 */
@Composable
private fun CampaignTitle(campaign: CampaignListItem) {
    if (usesStackedLayout()) {
        Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4)) {
            CampaignName(campaign.name)
            CampaignStatusBadges(campaign.status, campaign.isSettled)
        }
    } else {
        Row(horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8)) {
            CampaignName(campaign.name, Modifier.weight(1f))
            Column(
                verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4),
                horizontalAlignment = Alignment.End,
            ) {
                CampaignStatusBadges(campaign.status, campaign.isSettled)
            }
        }
    }
}

/**
 * 開團的名稱
 *
 * @param name 名稱
 * @param modifier 套用在文字的 modifier
 */
@Composable
private fun CampaignName(name: String, modifier: Modifier = Modifier) {
    Text(name, modifier, color = LKTheme.colors.textPrimary, style = LKTheme.typography.headline)
}

/**
 * 訂單筆數與應收，以及到貨與收款的進度
 *
 * @param figures 開團的訂單彙總
 */
@Composable
private fun CampaignFigures(figures: CampaignListFigures) {
    val locale = currentLocale
    val palette = LedgerPalette.current
    BLAmountText(
        text = pluralStringResource(
            R.plurals.common_general_label_ld_orders2,
            figures.orderCount,
            formatCount(figures.orderCount),
            formatTwd(figures.receivables, locale),
        ),
        style = LKTheme.typography.subhead,
        color = LKTheme.colors.textSecondary,
    )
    CampaignProgress(
        label = stringResource(R.string.campaigns_list_label_arrived),
        value = formatProgress(figures.arrivedCount, figures.expectedArrivalCount),
        ratio = figures.arrivalRatio,
        tint = palette.accent,
    )
    CampaignProgress(
        label = stringResource(R.string.orders_detail_label_payment),
        value = formatTwd(figures.receivedAmount, locale),
        ratio = figures.receivedRatio,
        tint = palette.green,
    )
}

/**
 * 一項進度，和整列一起朗讀
 *
 * [BLLabeledProgress] 自己是一個朗讀的元素，放在可以點擊的列裡會多停一次，所以改成提供名稱與數值給整列
 *
 * @param label 名稱
 * @param value 已經格式化的數值
 * @param ratio 0 到 1 的進度
 * @param tint 進度條的顏色
 */
@Composable
private fun CampaignProgress(
    label: String,
    value: String,
    ratio: Double,
    tint: Color,
) {
    BLLabeledProgress(
        label = label,
        value = value,
        progress = ratio.toFloat(),
        tint = tint,
        modifier = Modifier.clearAndSetSemantics {
            this[SemanticsProperties.Text] = listOf(AnnotatedString(label), AnnotatedString(value))
        },
    )
}

/** 開團中、已結團與沒有彙總的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun CampaignRowPreview() {
    LKTheme {
        Column(Modifier.background(LKTheme.colors.bgSurface)) {
            CampaignRow(previewCampaign, openDateText = null)
            CampaignRow(
                campaign = previewCampaign.copy(status = CampaignStatus.CLOSED, isSettled = true),
                openDateText = "4月10日 週五",
            )
            CampaignRow(previewCampaign.copy(figures = null), openDateText = null)
        }
    }
}

/** 預覽使用的開團 */
internal val previewCampaign = CampaignListItem(
    id = "CMP-1",
    name = "四月韓國團",
    status = CampaignStatus.ONGOING,
    isSettled = false,
    openDateEpochMillis = 0,
    figures = CampaignListFigures(
        orderCount = 3,
        receivables = "16780",
        receivedAmount = "11800",
        receivedRatio = 0.7,
        arrivedCount = 1,
        expectedArrivalCount = 3,
        arrivalRatio = 0.33,
    ),
)
