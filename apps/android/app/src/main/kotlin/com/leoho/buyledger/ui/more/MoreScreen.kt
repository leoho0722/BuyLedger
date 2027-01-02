package com.leoho.buyledger.ui.more

import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.wrapContentWidth
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.ui.designsystem.BLFormSection
import com.leoho.buyledger.ui.designsystem.BLIcons
import com.leoho.buyledger.ui.designsystem.BLNavigationRow
import com.leoho.buyledger.ui.designsystem.BLScreen
import com.leoho.buyledger.ui.designsystem.LedgerPalette
import com.leoho.buyledger.ui.navigation.AppScreenKey
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 工具、主檔與設定的入口
 *
 * @param onOpen 開啟使用者點選的畫面
 * @param modifier 外部傳入的 modifier
 */
@Composable
fun MoreScreen(onOpen: (AppScreenKey) -> Unit, modifier: Modifier = Modifier) {
    BLScreen(title = stringResource(R.string.common_action_label_more), modifier = modifier) { padding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(padding)
                .wrapContentWidth(Alignment.CenterHorizontally)
                .widthIn(max = LKSize.contentMax)
                .fillMaxWidth()
                .padding(start = LKSpacing.spacing16, end = LKSpacing.spacing16, bottom = LKSpacing.spacing16),
        ) {
            ToolsSection(onOpen)
            ManagementSection(onOpen)
            AppSection(onOpen)
        }
    }
}

/**
 * 工具
 *
 * @param onOpen 開啟使用者點選的畫面
 */
@Composable
private fun ToolsSection(onOpen: (AppScreenKey) -> Unit) {
    BLFormSection(title = stringResource(R.string.orders_list_label_tools)) {
        BLNavigationRow(
            label = stringResource(R.string.settings_more_label_exchange_rates),
            onClick = { onOpen(AppScreenKey.ExchangeRates) },
            icon = BLIcons.CurrencyExchange,
            iconTint = LedgerPalette.current.accent,
        )
    }
}

/**
 * 客戶、各種主檔與報價試算
 *
 * @param onOpen 開啟使用者點選的畫面
 */
@Composable
private fun ManagementSection(onOpen: (AppScreenKey) -> Unit) {
    val palette = LedgerPalette.current
    BLFormSection(title = stringResource(R.string.orders_detail_label_manage)) {
        BLNavigationRow(
            label = stringResource(R.string.settings_more_label_customers),
            onClick = { onOpen(AppScreenKey.Customers) },
            icon = BLIcons.People,
            iconTint = palette.purple,
        )
        BLNavigationRow(
            label = stringResource(R.string.orders_detail_label_order_source),
            onClick = { onOpen(AppScreenKey.OrderSources) },
            icon = BLIcons.ShoppingBag,
            iconTint = palette.teal,
        )
        BLNavigationRow(
            label = stringResource(R.string.orders_list_label_item_category),
            onClick = { onOpen(AppScreenKey.ProductCategories) },
            icon = BLIcons.Tag,
            iconTint = palette.orange,
        )
        BLNavigationRow(
            label = stringResource(R.string.orders_list_label_payment_method),
            onClick = { onOpen(AppScreenKey.PaymentMethods) },
            icon = BLIcons.CreditCard,
            iconTint = palette.red,
        )
        BLNavigationRow(
            label = stringResource(R.string.orders_lookup_label_fee_item),
            onClick = { onOpen(AppScreenKey.FeeItems) },
            icon = BLIcons.Percent,
            iconTint = palette.pink,
        )
        BLNavigationRow(
            label = stringResource(R.string.orders_edit_label_reconciliation_status),
            onClick = { onOpen(AppScreenKey.ReconciliationStatuses) },
            icon = BLIcons.SealCheck,
            iconTint = palette.indigo,
        )
        BLNavigationRow(
            label = stringResource(R.string.settings_more_label_quote_calculator),
            onClick = { onOpen(AppScreenKey.Quote) },
            icon = BLIcons.Function,
            iconTint = palette.green,
        )
    }
}

/**
 * App 本身的設定
 *
 * @param onOpen 開啟使用者點選的畫面
 */
@Composable
private fun AppSection(onOpen: (AppScreenKey) -> Unit) {
    BLFormSection(title = stringResource(R.string.more_section_app)) {
        BLNavigationRow(
            label = stringResource(R.string.orders_edit_title_settings),
            onClick = { onOpen(AppScreenKey.Settings) },
            icon = BLIcons.Gear,
        )
    }
}

/** 全部入口的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun MoreScreenPreview() {
    LKTheme { MoreScreen(onOpen = {}) }
}
