package com.leoho.buyledger.ui.customers

import androidx.compose.foundation.clickable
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
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.coremodel.CustomerTier
import com.leoho.buyledger.shared.presentation.customers.CustomerItem
import com.leoho.buyledger.shared.presentation.customers.CustomersContent
import com.leoho.buyledger.shared.presentation.customers.CustomersIntent
import com.leoho.buyledger.ui.designsystem.BLCenteredContent
import com.leoho.buyledger.ui.designsystem.BLLoadFailure
import com.leoho.buyledger.ui.designsystem.BLRowDivider
import com.leoho.buyledger.ui.designsystem.BLScreen
import com.leoho.buyledger.ui.designsystem.BLScreenLeading
import com.leoho.buyledger.ui.designsystem.BLSectionHeader
import com.leoho.buyledger.ui.designsystem.cardRow
import com.leoho.buyledger.ui.format.currentLocale
import com.leoho.buyledger.ui.format.formatCount
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKEmptyState
import io.github.leoho0722.leokit.components.LKIcons
import io.github.leoho0722.leokit.components.LKSpinner
import io.github.leoho0722.leokit.tokens.LKShapes
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing
import java.time.ZoneId
import java.time.ZoneOffset

/**
 * 客戶名單：前幾名的卡片與全部客戶，依累計消費由高到低
 *
 * @param content 要顯示的內容
 * @param timeZone 顯示訂單日期的時區
 * @param onIntent 送出畫面的意圖
 * @param onBack 回到更多
 * @param modifier 外部傳入的 modifier
 */
@Composable
fun CustomersScreen(
    content: CustomersContent,
    timeZone: ZoneId,
    onIntent: (CustomersIntent) -> Unit,
    onBack: () -> Unit,
    modifier: Modifier = Modifier,
) {
    BLScreen(
        title = stringResource(R.string.settings_more_label_customers),
        modifier = modifier,
        leading = BLScreenLeading.Back(onBack),
    ) { padding ->
        when (content) {
            CustomersContent.Loading -> BLCenteredContent(padding) {
                LKSpinner(contentDescription = stringResource(R.string.common_action_label_loading))
            }

            CustomersContent.Failed -> BLCenteredContent(padding) {
                BLLoadFailure(
                    title = stringResource(R.string.common_ui_label_unable_load),
                    message = stringResource(R.string.orders_general_message_orders_load_failed),
                    onRetry = { onIntent(CustomersIntent.RetryRequested) },
                )
            }

            is CustomersContent.Loaded -> if (content.customers.isEmpty()) {
                BLCenteredContent(padding) {
                    LKEmptyState(
                        title = stringResource(R.string.customers_list_label_no_customers),
                        message = stringResource(R.string.customers_list_message_create_order_see),
                        icon = LKIcons.User,
                    )
                }
            } else {
                CustomerList(
                    content = content,
                    timeZone = timeZone,
                    contentPadding = padding,
                    onSelect = { onIntent(CustomersIntent.CustomerTapped(it)) },
                )
            }
        }
    }
}

/**
 * 前幾名的卡片與全部客戶
 *
 * @param content 前幾名與全部客戶，至少一位
 * @param timeZone 顯示訂單日期的時區
 * @param contentPadding 避開標題列與系統列的距離
 * @param onSelect 使用者選了一位客戶，參數是客戶名稱
 */
@Composable
private fun CustomerList(
    content: CustomersContent.Loaded,
    timeZone: ZoneId,
    contentPadding: PaddingValues,
    onSelect: (String) -> Unit,
) {
    val customers = content.customers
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
        item(key = "top") {
            BLSectionHeader(
                title = stringResource(R.string.customers_list_label_top_count, content.topCustomerLimit)
                    .uppercase(locale),
                modifier = columnModifier,
            )
        }
        itemsIndexed(
            items = content.topCustomers,
            key = { _, customer -> "top/${customer.name}" },
        ) { index, item ->
            CustomerTopCard(
                customer = item,
                rank = index + 1,
                timeZone = timeZone,
                locale = locale,
                modifier = columnModifier
                    .padding(bottom = LKSpacing.spacing12)
                    .clip(LKShapes.lg)
                    .customerClickable(item.name, onSelect),
            )
        }
        item(key = "all") {
            BLSectionHeader(
                title = stringResource(R.string.customers_list_label_all_customers).uppercase(locale),
                modifier = columnModifier,
                detail = pluralStringResource(
                    R.plurals.customers_list_label_customer_count,
                    customers.size,
                    formatCount(customers.size),
                ),
            )
        }
        itemsIndexed(customers, key = { _, customer -> "all/${customer.name}" }) { index, item ->
            Column(columnModifier.cardRow(index, customers.lastIndex)) {
                CustomerRow(
                    customer = item,
                    timeZone = timeZone,
                    locale = locale,
                    modifier = Modifier.customerClickable(item.name, onSelect),
                )
                if (index < customers.lastIndex) BLRowDivider(startIndent = customerRowDividerInset)
            }
        }
        item(key = "bottom") { Spacer(Modifier.height(LKSpacing.spacing16)) }
    }
}

/**
 * 整個區塊是一個按鈕，輔助功能朗讀「查看訂單」
 *
 * @param name 客戶名稱
 * @param onSelect 使用者選了這位客戶
 * @return 加上點擊的 modifier
 */
@Composable
private fun Modifier.customerClickable(name: String, onSelect: (String) -> Unit): Modifier = clickable(
    onClickLabel = stringResource(R.string.customers_list_accessibility_view_orders, name),
    role = Role.Button,
) { onSelect(name) }

/** 預覽使用的客戶 */
private val previewCustomers = listOf(
    CustomerItem("王小明", CustomerTier.VIP, orderCount = 12, totalSpent = "48200", lastOrderEpochMillis = 0),
    CustomerItem("Amy Chen", CustomerTier.REGULAR, orderCount = 5, totalSpent = "12650.5", lastOrderEpochMillis = 0),
    CustomerItem("林怡君", CustomerTier.NEW, orderCount = 1, totalSpent = "980", lastOrderEpochMillis = 0),
    CustomerItem("Sora", CustomerTier.NEW, orderCount = 0, totalSpent = "0", lastOrderEpochMillis = 0),
)

/** 有客戶的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun CustomersScreenPreview() {
    LKTheme {
        CustomersScreen(
            content = CustomersContent.Loaded(previewCustomers),
            timeZone = ZoneOffset.UTC,
            onIntent = {},
            onBack = {},
        )
    }
}

/** 沒有客戶的預覽 */
@PreviewLightDark
@Composable
internal fun CustomersScreenEmptyPreview() {
    LKTheme {
        CustomersScreen(CustomersContent.Loaded(emptyList()), ZoneOffset.UTC, onIntent = {}, onBack = {})
    }
}

/** 讀取失敗的預覽 */
@PreviewLightDark
@Composable
internal fun CustomersScreenFailedPreview() {
    LKTheme {
        CustomersScreen(CustomersContent.Failed, ZoneOffset.UTC, onIntent = {}, onBack = {})
    }
}
