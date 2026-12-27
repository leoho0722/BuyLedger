package com.leoho.buyledger.ui.insights

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.heading
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.insights.InsightsOrderHeatmap
import com.leoho.buyledger.ui.designsystem.chart.BLHeatmap
import com.leoho.buyledger.ui.designsystem.chart.ChartDefaults
import com.leoho.buyledger.ui.designsystem.chart.HeatmapValue
import com.leoho.buyledger.ui.format.currentLocale
import com.leoho.buyledger.ui.format.formatWeekdayInitials
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKCard
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 近幾週每天下單筆數的熱度圖
 *
 * @param heatmap 每天的筆數
 * @param modifier 套用在整張卡片的 modifier
 */
@Composable
internal fun InsightsHeatmapCard(heatmap: InsightsOrderHeatmap, modifier: Modifier = Modifier) {
    val values = remember(heatmap) { heatmapValues(heatmap) }
    LKCard(modifier.fillMaxWidth()) {
        Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12)) {
            Text(
                text = stringResource(
                    R.string.insights_chart_label_heatmap_past_weeks,
                    ChartDefaults.HEATMAP_WEEK_COUNT,
                ),
                modifier = Modifier.semantics { heading() },
                color = LKTheme.colors.textPrimary,
                style = LKTheme.typography.label,
            )
            BLHeatmap(values, heatmap.maxCount, formatWeekdayInitials(currentLocale))
        }
    }
}

/**
 * 把每天的下單筆數轉成熱度圖的資料
 *
 * @param heatmap 有訂單的日子
 * @return 順序相同的格子
 */
internal fun heatmapValues(heatmap: InsightsOrderHeatmap): List<HeatmapValue> =
    heatmap.cells.map { HeatmapValue(it.week, it.weekday, it.orderCount) }

/** 熱度圖卡片的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun InsightsHeatmapCardPreview() {
    LKTheme { InsightsHeatmapCard(previewHeatmap) }
}
