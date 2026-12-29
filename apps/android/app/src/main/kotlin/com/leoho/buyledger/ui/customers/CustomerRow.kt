package com.leoho.buyledger.ui.customers

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.unit.Dp
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.CustomerTier
import com.leoho.buyledger.shared.presentation.customers.CustomerItem
import com.leoho.buyledger.ui.designsystem.usesStackedLayout
import com.leoho.buyledger.ui.format.DateStyle
import com.leoho.buyledger.ui.format.formatCount
import com.leoho.buyledger.ui.format.formatDate
import com.leoho.buyledger.ui.format.formatTwd
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKAvatar
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing
import java.time.ZoneId
import java.util.Locale

/** 列之間的分隔線對齊文字起點的縮排 */
internal val customerRowDividerInset: Dp = LKSpacing.spacing16 + LKSize.avatarMd + LKSpacing.spacing8

/**
 * 全部客戶裡的一列：頭像、名稱、分級與筆數，以及累計消費與最近訂單日期
 *
 * LeoKit 的清單列沒有放頭像的位置，所以自己排列
 *
 * @param customer 要顯示的客戶
 * @param timeZone 顯示日期的時區
 * @param locale 顯示的語言
 * @param modifier 外部傳入的 modifier
 */
@Composable
internal fun CustomerRow(
    customer: CustomerItem,
    timeZone: ZoneId,
    locale: Locale,
    modifier: Modifier = Modifier,
) {
    Row(
        modifier = modifier
            .fillMaxWidth()
            .padding(horizontal = LKSpacing.spacing16, vertical = LKSpacing.spacing12),
        horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
        verticalAlignment = Alignment.CenterVertically,
    ) {
        // 名稱會朗讀，不重複朗讀頭像
        LKAvatar(name = customer.name, decorative = true)
        if (usesStackedLayout()) {
            Column(Modifier.weight(1f), verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4)) {
                CustomerIdentity(customer, isEmphasized = false)
                CustomerAmounts(customer, timeZone, locale, Alignment.Start)
            }
        } else {
            CustomerIdentity(customer, isEmphasized = false, Modifier.weight(1f))
            CustomerAmounts(customer, timeZone, locale, Alignment.End)
        }
    }
}

/**
 * 名稱、分級與訂單筆數
 *
 * @param customer 要顯示的客戶
 * @param isEmphasized 是否強調 VIP，前幾名的卡片使用
 * @param modifier 外部傳入的 modifier
 */
@Composable
internal fun CustomerIdentity(
    customer: CustomerItem,
    isEmphasized: Boolean,
    modifier: Modifier = Modifier,
) {
    val tierTitle = stringResource(
        when (customer.tier) {
            CustomerTier.NEW -> R.string.customers_list_label_new
            CustomerTier.REGULAR -> R.string.customers_list_label_returning
            CustomerTier.VIP -> R.string.customers_tier_vip
        },
    )
    val isVip = customer.tier == CustomerTier.VIP
    val typography = LKTheme.typography
    val colors = LKTheme.colors
    Column(modifier, verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing2)) {
        Text(customer.name, color = colors.textPrimary, style = typography.label)
        Row(horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing4)) {
            Text(
                text = if (isVip && isEmphasized) "★ $tierTitle" else tierTitle,
                modifier = Modifier.alignByBaseline(),
                color = if (isVip) colors.brandInk else colors.textSecondary,
                style = if (isVip && isEmphasized) typography.labelSm else typography.caption,
            )
            Text(
                text = "· " + pluralStringResource(
                    R.plurals.customers_list_label_order_count,
                    customer.orderCount,
                    formatCount(customer.orderCount),
                ),
                modifier = Modifier.alignByBaseline(),
                color = colors.textSecondary,
                style = typography.caption,
            )
        }
    }
}

/**
 * 累計消費與最近訂單日期
 *
 * @param customer 要顯示的客戶
 * @param timeZone 顯示日期的時區
 * @param locale 顯示的語言
 * @param alignment 兩行文字對齊的一側
 */
@Composable
private fun CustomerAmounts(
    customer: CustomerItem,
    timeZone: ZoneId,
    locale: Locale,
    alignment: Alignment.Horizontal,
) {
    Column(verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing2), horizontalAlignment = alignment) {
        Text(
            text = formatTwd(customer.totalSpent, locale),
            color = LKTheme.colors.textPrimary,
            style = LKTheme.typography.label,
        )
        Text(
            text = formatDate(customer.lastOrderEpochMillis, DateStyle.MONTH_DAY, timeZone, locale),
            color = LKTheme.colors.textSecondary,
            style = LKTheme.typography.caption,
        )
    }
}
