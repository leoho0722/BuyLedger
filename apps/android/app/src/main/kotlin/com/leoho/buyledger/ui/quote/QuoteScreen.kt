package com.leoho.buyledger.ui.quote

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.layout.wrapContentWidth
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.LaunchedEffect
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.shared.capabilities.NetworkFailure
import com.leoho.buyledger.shared.coremodel.FeeCalculation
import com.leoho.buyledger.shared.presentation.quote.QuoteAmounts
import com.leoho.buyledger.shared.presentation.quote.QuoteContent
import com.leoho.buyledger.shared.presentation.quote.QuoteCostKind
import com.leoho.buyledger.shared.presentation.quote.QuoteCostLine
import com.leoho.buyledger.shared.presentation.quote.QuoteEstimate
import com.leoho.buyledger.shared.presentation.quote.QuoteFee
import com.leoho.buyledger.shared.presentation.quote.QuoteIntent
import com.leoho.buyledger.shared.presentation.quote.QuotePicker
import com.leoho.buyledger.shared.presentation.quote.QuoteProfit
import com.leoho.buyledger.shared.presentation.quote.QuoteRateStatus
import com.leoho.buyledger.ui.components.CurrencyPicker
import com.leoho.buyledger.ui.designsystem.BLOptionPicker
import com.leoho.buyledger.ui.designsystem.BLScreen
import com.leoho.buyledger.ui.designsystem.BLScreenLeading
import com.leoho.buyledger.ui.designsystem.OptionEmptyState
import com.leoho.buyledger.ui.designsystem.OptionSelection
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 報價試算：由商品金額、運費、費用與目標毛利算出建議售價與成本明細
 *
 * @param content 要顯示的內容
 * @param onIntent 送出畫面的意圖
 * @param onBack 回到更多
 * @param modifier 外部傳入的 modifier
 */
@Composable
fun QuoteScreen(
    content: QuoteContent,
    onIntent: (QuoteIntent) -> Unit,
    onBack: () -> Unit,
    modifier: Modifier = Modifier,
) {
    BLScreen(
        title = stringResource(R.string.settings_more_label_quote_calculator),
        modifier = modifier,
        leading = BLScreenLeading.Back(onBack),
    ) { padding ->
        Column(
            modifier = Modifier
                .fillMaxSize()
                .verticalScroll(rememberScrollState())
                .padding(padding)
                .wrapContentWidth(Alignment.CenterHorizontally)
                .widthIn(max = LKSize.contentMax)
                .fillMaxWidth()
                .padding(LKSpacing.spacing16),
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing16),
        ) {
            QuoteStatusBanner(
                rateStatus = content.rateStatus,
                estimate = content.estimate,
                onRetry = { onIntent(QuoteIntent.RetryRequested) },
            )
            QuoteInputCard(content.fromCurrencyCode, content.amounts, onIntent)
            QuoteFeesCard(content, onIntent)
            QuotePriceCard(content.estimate)
            QuoteBreakdownCard(content.estimate)
        }
    }
    QuotePickers(content, onIntent)
}

/**
 * 目前開啟的選擇器；開啟時收起鍵盤
 *
 * @param content 目前的選擇器、選項與已經選擇的項目
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun QuotePickers(content: QuoteContent, onIntent: (QuoteIntent) -> Unit) {
    val focusManager = LocalFocusManager.current
    LaunchedEffect(content.presentedPicker) {
        if (content.presentedPicker != null) focusManager.clearFocus()
    }
    val onDismiss = { onIntent(QuoteIntent.PickerDismissed) }
    when (content.presentedPicker) {
        QuotePicker.CURRENCY -> CurrencyPicker(
            title = stringResource(R.string.fx_rates_label_select_source_currency),
            currencyCodes = content.availableCurrencyCodes,
            selectedCode = content.fromCurrencyCode,
            onSelect = { onIntent(QuoteIntent.CurrencySelected(it)) },
            onDismissRequest = onDismiss,
        )

        QuotePicker.ORDER_SOURCE -> NamePicker(
            title = stringResource(R.string.orders_edit_label_select_order_source),
            names = content.orderSourceOptions,
            selectedName = content.orderSource,
            emptyState = OptionEmptyState(
                title = stringResource(R.string.orders_edit_label_no_sources),
                message = stringResource(R.string.quote_calculator_message_no_order_sources),
            ),
            onSelect = { onIntent(QuoteIntent.OrderSourceSelected(it)) },
            onDismiss = onDismiss,
        )

        QuotePicker.PAYMENT_METHOD -> NamePicker(
            title = stringResource(R.string.orders_list_label_select_payment_method),
            names = content.paymentMethodOptions,
            selectedName = content.paymentMethod,
            emptyState = OptionEmptyState(
                title = stringResource(R.string.orders_edit_label_no_payment_methods),
                message = stringResource(R.string.quote_calculator_message_no_accepted_payment_methods),
            ),
            onSelect = { onIntent(QuoteIntent.PaymentMethodSelected(it)) },
            onDismiss = onDismiss,
        )

        QuotePicker.FEE_ITEM -> NamePicker(
            title = stringResource(R.string.orders_lookup_label_fee_item),
            names = content.feeItemOptions,
            // 已經加入的費用不在選項裡，所以沒有目前的選擇
            selectedName = "",
            emptyState = OptionEmptyState(
                title = stringResource(R.string.orders_edit_label_no_fee_items),
                message = stringResource(R.string.quote_calculator_message_no_addable_fee_items),
            ),
            onSelect = { onIntent(QuoteIntent.FeeItemSelected(it)) },
            onDismiss = onDismiss,
        )

        null -> Unit
    }
}

/**
 * 選擇一個主檔的名稱
 *
 * @param title 標題
 * @param names 可以選的名稱
 * @param selectedName 目前的選擇；還沒選時是空字串
 * @param emptyState 沒有名稱可以選時的說明
 * @param onSelect 使用者選了一個名稱
 * @param onDismiss 使用者沒有選擇就關閉
 */
@Composable
private fun NamePicker(
    title: String,
    names: List<String>,
    selectedName: String,
    emptyState: OptionEmptyState,
    onSelect: (String) -> Unit,
    onDismiss: () -> Unit,
) {
    BLOptionPicker(
        title = title,
        options = names,
        displayName = { it },
        selection = OptionSelection.Single(selectedName.ifEmpty { null }, onSelect),
        emptyState = emptyState,
        onDismissRequest = onDismiss,
    )
}

/** 算出建議售價的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Preview(heightDp = 1800)
@Composable
internal fun QuoteScreenPreview() {
    LKTheme { QuoteScreen(previewContent, onIntent = {}, onBack = {}) }
}

/** 讀取失敗、沒有匯率的預覽 */
@PreviewLightDark
@Composable
internal fun QuoteScreenFailedPreview() {
    LKTheme {
        QuoteScreen(
            content = previewContent.copy(
                rateStatus = QuoteRateStatus.Unavailable(NetworkFailure.Transport),
                orderSource = "",
                paymentMethod = "",
                fees = emptyList(),
                estimate = QuoteEstimate.RateUnavailable,
            ),
            onIntent = {},
            onBack = {},
        )
    }
}

/** 目標毛利太高、算不出售價的預覽 */
@Preview(heightDp = 1600)
@Composable
private fun QuoteScreenShareUnavailablePreview() {
    LKTheme {
        QuoteScreen(previewContent.copy(estimate = QuoteEstimate.ShareUnavailable), onIntent = {}, onBack = {})
    }
}

/** 預覽用的內容，已經算出建議售價 */
private val previewContent = QuoteContent(
    rateStatus = QuoteRateStatus.Usable,
    fromCurrencyCode = "KRW",
    availableCurrencyCodes = listOf("KRW", "JPY", "USD"),
    amounts = QuoteAmounts(
        itemPrice = "43860",
        foreignDomesticShipping = "0",
        domesticShippingTwd = "60",
        internationalShippingTwd = "0",
        targetMarginPercent = "30",
    ),
    orderSource = "官網",
    orderSourceOptions = listOf("官網"),
    paymentMethod = "信用卡",
    paymentMethodOptions = listOf("信用卡"),
    fees = listOf(
        QuoteFee("包材費", FeeCalculation.FIXED_AMOUNT, value = "30"),
        QuoteFee("金流手續費", FeeCalculation.RATE, value = "2.75"),
    ),
    feeItemOptions = emptyList(),
    estimate = QuoteEstimate.Available(
        suggestedTwd = "1630",
        profit = QuoteProfit(amountTwd = "495.175", marginPercent = "30.38"),
        costLines = listOf(
            QuoteCostLine("itemCost", QuoteCostKind.ItemCost, amountTwd = "1000", share = 0.881),
            QuoteCostLine("domesticShipping", QuoteCostKind.DomesticShipping, amountTwd = "60", share = 0.053),
            QuoteCostLine("fee:包材費", QuoteCostKind.Fee("包材費"), amountTwd = "30", share = 0.026),
            QuoteCostLine("fee:金流手續費", QuoteCostKind.Fee("金流手續費"), amountTwd = "44.825", share = 0.04),
        ),
        totalCostTwd = "1134.825",
    ),
    presentedPicker = null,
)
