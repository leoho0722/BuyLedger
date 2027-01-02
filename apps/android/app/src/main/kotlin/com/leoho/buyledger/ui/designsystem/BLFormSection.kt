package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.draw.drawWithContent
import androidx.compose.ui.geometry.Offset
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import androidx.compose.ui.unit.Density
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKShapes
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 表單的一個區塊：標題、一張卡片與說明；卡片裡相鄰的兩列之間自動畫分隔線
 *
 * `BL…Row` 自己有邊距；其他內容 (例如 [BLTextField]) 要加上 [formRowPadding]
 *
 * @param title 標題；沒有時為 `null`
 * @param footer 卡片下方的說明；沒有時為 `null`
 * @param modifier 套用在整個區塊的 modifier
 * @param content 由上而下的每一列
 */
@Composable
fun BLFormSection(
    title: String? = null,
    footer: String? = null,
    modifier: Modifier = Modifier,
    content: @Composable ColumnScope.() -> Unit,
) {
    val rows = remember { DividedRows() }
    Column(modifier.fillMaxWidth()) {
        if (title != null) BLSectionHeader(title)
        Column(
            modifier = Modifier
                .fillMaxWidth()
                .clip(LKShapes.lg)
                .background(LKTheme.colors.bgSurface)
                .drawDividers(rows, LKTheme.colors.borderSubtle)
                .border(LKSize.hairline, LKTheme.colors.borderSubtle, LKShapes.lg),
            verticalArrangement = rows,
            content = content,
        )
        if (footer != null) {
            Text(
                text = footer,
                modifier = Modifier.padding(horizontal = LKSpacing.spacing16, vertical = LKSpacing.spacing8),
                color = LKTheme.colors.textSecondary,
                style = LKTheme.typography.footnote,
            )
        }
    }
}

/**
 * 表單一列的邊距；文字和同一張卡片的其他列對齊
 *
 * @return 加上邊距的 modifier
 */
fun Modifier.formRowPadding(): Modifier = padding(horizontal = LKSpacing.spacing16, vertical = LKSpacing.spacing12)

/** 由上往下緊鄰排列，並記住相鄰兩列的交界；高度是 0 的列不算 */
private class DividedRows : Arrangement.Vertical {

    /** 每條分隔線的位置 */
    var dividerOffsets: List<Int> by mutableStateOf(emptyList())
        private set

    /**
     * 由上往下排列每一列，並記下分隔線的位置
     *
     * @receiver 換算尺寸的密度
     * @param totalSize 可以使用的高度
     * @param sizes 每一列的高度
     * @param outPositions 寫入每一列的位置
     */
    override fun Density.arrange(
        totalSize: Int,
        sizes: IntArray,
        outPositions: IntArray,
    ) {
        var position = 0
        val offsets = mutableListOf<Int>()
        sizes.forEachIndexed { index, size ->
            if (size > 0 && position > 0) offsets += position
            outPositions[index] = position
            position += size
        }
        dividerOffsets = offsets
    }
}

/**
 * 在每一列的交界畫分隔線，起點和文字對齊
 *
 * @param rows 記住交界的排列方式
 * @param color 分隔線的顏色
 * @return 加上分隔線的 modifier
 */
private fun Modifier.drawDividers(rows: DividedRows, color: Color): Modifier = drawWithContent {
    drawContent()
    val start = LKSpacing.spacing16.toPx()
    rows.dividerOffsets.forEach { offset ->
        val y = offset.toFloat()
        drawLine(color, Offset(start, y), Offset(size.width, y), strokeWidth = LKSize.hairline.toPx())
    }
}

/** 各種列與輸入欄位的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun BLFormSectionPreview() {
    LKTheme {
        Column(Modifier.background(LKTheme.colors.bgCanvas).padding(LKSpacing.spacing16)) {
            BLFormSection(title = "訂單資訊", footer = "合併後的金額會重新計算") {
                BLValueRow("訂單編號", "A-1024")
                BLTextField("王小明", onValueChange = {}, label = "客戶名稱", Modifier.formRowPadding())
                BLNumberRow("收款金額", value = "2500", onValueChange = {})
                BLToggleRow("已經對帳", isOn = true, onChange = {})
            }
        }
    }
}
