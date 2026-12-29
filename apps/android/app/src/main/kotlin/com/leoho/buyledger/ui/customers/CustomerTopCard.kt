package com.leoho.buyledger.ui.customers

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.material3.HorizontalDivider
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.text.font.FontWeight
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.presentation.customers.CustomerItem
import com.leoho.buyledger.ui.designsystem.usesStackedLayout
import com.leoho.buyledger.ui.format.DateStyle
import com.leoho.buyledger.ui.format.formatDate
import com.leoho.buyledger.ui.format.formatTwd
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKAvatar
import io.github.leoho0722.leokit.components.LKAvatarSize
import io.github.leoho0722.leokit.components.LKBadge
import io.github.leoho0722.leokit.components.LKBadgeTone
import io.github.leoho0722.leokit.components.LKCard
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing
import java.time.ZoneId
import java.util.Locale

/**
 * 累計消費前幾名的客戶卡片
 *
 * @param customer 要顯示的客戶
 * @param rank 名次，從 1 開始；只有第一名用品牌色
 * @param timeZone 顯示日期的時區
 * @param locale 顯示的語言
 * @param modifier 外部傳入的 modifier
 */
@Composable
internal fun CustomerTopCard(
    customer: CustomerItem,
    rank: Int,
    timeZone: ZoneId,
    locale: Locale,
    modifier: Modifier = Modifier,
) {
    LKCard(modifier) {
        Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing8)) {
            CardHeader(customer, rank)
            HorizontalDivider(thickness = LKSize.hairline, color = LKTheme.colors.borderSubtle)
            CardSummary(customer, timeZone, locale)
        }
    }
}

/**
 * 頭像、名稱與名次；字級放大時名稱排到頭像下方，使用整張卡片的寬度
 *
 * @param customer 要顯示的客戶
 * @param rank 名次
 */
@Composable
private fun CardHeader(customer: CustomerItem, rank: Int) {
    val isStacked = usesStackedLayout()
    Row(
        modifier = Modifier.fillMaxWidth(),
        horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        LKAvatar(name = customer.name, size = LKAvatarSize.Large, decorative = true)
        if (isStacked) {
            Spacer(Modifier.weight(1f))
        } else {
            CustomerIdentity(customer, isEmphasized = true, Modifier.weight(1f))
        }
        LKBadge(
            label = stringResource(R.string.customers_rank, rank),
            tone = if (rank == 1) LKBadgeTone.Brand else LKBadgeTone.Neutral,
        )
    }
    if (isStacked) CustomerIdentity(customer, isEmphasized = true)
}

/**
 * 累計消費與最近訂單日期；字級放大時上下排列
 *
 * @param customer 要顯示的客戶
 * @param timeZone 顯示日期的時區
 * @param locale 顯示的語言
 */
@Composable
private fun CardSummary(
    customer: CustomerItem,
    timeZone: ZoneId,
    locale: Locale,
) {
    val total = formatTwd(customer.totalSpent, locale)
    val lastOrderDate = formatDate(customer.lastOrderEpochMillis, DateStyle.MONTH_DAY, timeZone, locale)
    if (usesStackedLayout()) {
        SpendingTotal(total, locale)
        RecentOrder(lastOrderDate, locale, Alignment.Start)
    } else {
        Row(Modifier.fillMaxWidth(), horizontalArrangement = Arrangement.SpaceBetween) {
            SpendingTotal(total, locale)
            RecentOrder(lastOrderDate, locale, Alignment.End)
        }
    }
}

/**
 * 累計消費
 *
 * @param total 已經格式化的金額
 * @param locale 顯示的語言
 */
@Composable
private fun SpendingTotal(total: String, locale: Locale) {
    Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing2)) {
        SummaryLabel(stringResource(R.string.customers_list_label_total_spending), locale)
        Text(
            text = total,
            color = LKTheme.colors.textPrimary,
            style = LKTheme.typography.title3.copy(fontWeight = FontWeight.Bold),
        )
    }
}

/**
 * 最近訂單
 *
 * @param date 已經格式化的日期
 * @param locale 顯示的語言
 * @param alignment 兩行文字對齊的一側
 */
@Composable
private fun RecentOrder(
    date: String,
    locale: Locale,
    alignment: Alignment.Horizontal,
) {
    Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing2), horizontalAlignment = alignment) {
        SummaryLabel(stringResource(R.string.customers_list_label_recent_orders), locale)
        Text(date, color = LKTheme.colors.textPrimary, style = LKTheme.typography.label)
    }
}

/**
 * 數字上方的名稱
 *
 * @param text 名稱，英文顯示成大寫
 * @param locale 顯示的語言
 */
@Composable
private fun SummaryLabel(text: String, locale: Locale) {
    Text(text.uppercase(locale), color = LKTheme.colors.textSecondary, style = LKTheme.typography.caption)
}
