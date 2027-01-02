package com.leoho.buyledger.ui.components

import androidx.compose.foundation.background
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.CompositionLocalProvider
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.layout.layout
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import androidx.compose.ui.unit.Density
import androidx.compose.ui.unit.Dp
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.OrderStatus
import com.leoho.buyledger.ui.designsystem.BLAmountText
import com.leoho.buyledger.ui.designsystem.BLIcons
import com.leoho.buyledger.ui.designsystem.BLRowDivider
import com.leoho.buyledger.ui.designsystem.usesStackedLayout
import com.leoho.buyledger.ui.format.AmountSign
import com.leoho.buyledger.ui.format.DateStyle
import com.leoho.buyledger.ui.format.currentLocale
import com.leoho.buyledger.ui.format.formatDate
import com.leoho.buyledger.ui.format.formatRevenueAndProfit
import com.leoho.buyledger.ui.format.formatTwd
import com.leoho.buyledger.ui.format.joinNames
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKAvatar
import io.github.leoho0722.leokit.components.LKBadge
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing
import java.time.ZoneId
import java.time.ZoneOffset

/** 內容行之間的間距，也是內容到上下分隔線的間距 */
private val contentSpacing = LKSpacing.spacing8

/** 訂單列之間的分隔線對齊文字起點的縮排 */
val orderRowDividerInset: Dp = LKSpacing.spacing16 + LKSize.avatarMd + LKSpacing.spacing12

/** [BLOrderRow] 右欄的內容，金額都是正規化的十進位字串 */
sealed interface OrderRowTrailing {

    /**
     * 狀態、實際收款與獲利
     *
     * @property status 訂單狀態
     * @property revenue 實際收款
     * @property profit 獲利，可能是負數
     */
    data class StatusAndProfit(
        val status: OrderStatus,
        val revenue: String,
        val profit: String,
    ) : OrderRowTrailing

    /**
     * 客戶實付，合併訂單時使用
     *
     * @property amount 客戶實付的金額
     */
    data class ChargedAmount(val amount: String) : OrderRowTrailing
}

/**
 * 清單裡的一筆訂單，朗讀成一個元素，金額以狀態朗讀
 *
 * @param customerName 客戶名稱
 * @param orderedAtEpochMillis 訂單日期
 * @param itemSummary 商品摘要，每項商品一行；沒有商品名稱時為 `null`
 * @param categories 商品類別的名稱，空白的名稱會略過
 * @param trailing 右欄的內容，大字級時移到左欄下方
 * @param timeZone 顯示訂單日期的時區
 * @param modifier 套用在整列的 modifier
 * @param isShowingDate 是否顯示訂單日期
 */
@Composable
fun BLOrderRow(
    customerName: String,
    orderedAtEpochMillis: Long,
    itemSummary: String?,
    categories: List<String>,
    trailing: OrderRowTrailing,
    timeZone: ZoneId,
    modifier: Modifier = Modifier,
    isShowingDate: Boolean = true,
) {
    val locale = currentLocale
    val amounts = when (trailing) {
        is OrderRowTrailing.StatusAndProfit -> formatRevenueAndProfit(trailing.revenue, trailing.profit, locale)
        is OrderRowTrailing.ChargedAmount -> formatTwd(trailing.amount, locale)
    }
    val categoryNames = joinNames(categories, omitsBlank = true)
    val isStacked = usesStackedLayout()
    Row(
        modifier = modifier
            .fillMaxWidth()
            .semantics(mergeDescendants = true) { stateDescription = amounts }
            .padding(horizontal = LKSpacing.spacing16, vertical = contentSpacing),
        horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing12),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        FixedSizeAvatar(customerName)
        Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(contentSpacing)) {
            Text(customerName, color = LKTheme.colors.textPrimary, style = LKTheme.typography.label)
            if (isShowingDate) {
                Text(
                    text = formatDate(orderedAtEpochMillis, DateStyle.MONTH_DAY, timeZone, locale),
                    color = LKTheme.colors.textSecondary,
                    style = LKTheme.typography.caption,
                )
            }
            Text(
                text = itemSummary ?: stringResource(R.string.orders_general_label_unnamed_item),
                color = LKTheme.colors.textSecondary,
                style = LKTheme.typography.footnote,
            )
            if (categoryNames.isNotEmpty()) LKBadge(categoryNames, icon = BLIcons.Tag)
            if (isStacked) TrailingColumn(trailing, Alignment.Start)
        }
        if (!isStacked) TrailingColumn(trailing, Alignment.End, Modifier.limitedToHalfWidth())
    }
}

/**
 * 客戶頭像，只是裝飾；圓形的大小固定，所以首字不隨字級放大，否則會被截斷
 *
 * @param name 客戶名稱
 */
@Composable
private fun FixedSizeAvatar(name: String) {
    val density = LocalDensity.current
    CompositionLocalProvider(LocalDensity provides Density(density.density, fontScale = 1f)) {
        LKAvatar(name = name, decorative = true)
    }
}

/**
 * 右欄：狀態與金額，或客戶實付；金額由整列的狀態朗讀
 *
 * @param trailing 要顯示的內容
 * @param alignment 對齊的一側
 * @param modifier 套用在右欄的 modifier
 */
@Composable
private fun TrailingColumn(
    trailing: OrderRowTrailing,
    alignment: Alignment.Horizontal,
    modifier: Modifier = Modifier,
) {
    val locale = currentLocale
    val colors = LKTheme.colors
    val typography = LKTheme.typography
    val silent = Modifier.clearAndSetSemantics {}
    Column(modifier, Arrangement.spacedBy(LKSpacing.spacing4), alignment) {
        when (trailing) {
            is OrderRowTrailing.StatusAndProfit -> {
                BLStatusBadge(trailing.status)
                BLAmountText(formatTwd(trailing.revenue, locale), silent, typography.label, colors.textPrimary)
                BLAmountText(
                    text = formatTwd(trailing.profit, locale, AmountSign.ALWAYS),
                    modifier = silent,
                    style = typography.labelSm,
                    color = profitColor(trailing.profit),
                )
            }

            is OrderRowTrailing.ChargedAmount -> {
                BLAmountText(formatTwd(trailing.amount, locale), silent, typography.label, colors.textPrimary)
                Text(
                    text = stringResource(R.string.orders_edit_label_customer_payment),
                    color = colors.textSecondary,
                    style = typography.caption,
                )
            }
        }
    }
}

/**
 * 獲利的顏色：0 以上是成功色，負數是危險色，讀不懂時是次要的文字色
 *
 * @param profit 正規化的十進位字串
 * @return 文字的顏色
 */
@Composable
private fun profitColor(profit: String): Color {
    val sign = profit.toBigDecimalOrNull()?.signum() ?: return LKTheme.colors.textSecondary
    return if (sign >= 0) LKTheme.colors.successInk else LKTheme.colors.dangerInk
}

/**
 * 最多使用可用寬度的一半，金額很長時由文字縮小，不擠壓名稱
 *
 * @return 限制寬度的 modifier
 */
private fun Modifier.limitedToHalfWidth(): Modifier = layout { measurable, constraints ->
    val placeable = measurable.measure(constraints.copy(minWidth = 0, maxWidth = constraints.maxWidth / 2))
    layout(placeable.width, placeable.height) { placeable.placeRelative(0, 0) }
}

/** 一般訂單、虧損、沒有商品名稱與客戶實付的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun BLOrderRowPreview() {
    LKTheme {
        Column(Modifier.background(LKTheme.colors.bgSurface)) {
            BLOrderRow(
                customerName = "王小明",
                orderedAtEpochMillis = 0,
                itemSummary = "保溫瓶 x2\n旅行收納袋 x1",
                categories = listOf("生活用品", "旅行"),
                trailing = OrderRowTrailing.StatusAndProfit(OrderStatus.ARRIVED, "2500", "480"),
                timeZone = ZoneOffset.UTC,
            )
            BLRowDivider(startIndent = orderRowDividerInset)
            BLOrderRow(
                customerName = "Amy Chen",
                orderedAtEpochMillis = 0,
                itemSummary = null,
                categories = emptyList(),
                trailing = OrderRowTrailing.StatusAndProfit(OrderStatus.PARTIALLY_ARRIVED, "1234567890", "-120"),
                timeZone = ZoneOffset.UTC,
                isShowingDate = false,
            )
            BLRowDivider(startIndent = orderRowDividerInset)
            BLOrderRow(
                customerName = "林怡君",
                orderedAtEpochMillis = 0,
                itemSummary = "護手霜 x3",
                categories = listOf("美妝"),
                trailing = OrderRowTrailing.ChargedAmount("980"),
                timeZone = ZoneOffset.UTC,
                isShowingDate = false,
            )
        }
    }
}
