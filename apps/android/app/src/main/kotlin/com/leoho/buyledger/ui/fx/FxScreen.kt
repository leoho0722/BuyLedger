package com.leoho.buyledger.ui.fx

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
import com.leoho.buyledger.shared.presentation.fx.FxContent
import com.leoho.buyledger.shared.presentation.fx.FxIntent
import com.leoho.buyledger.shared.presentation.fx.FxListedRate
import com.leoho.buyledger.shared.presentation.fx.FxPicker
import com.leoho.buyledger.ui.components.CurrencyPicker
import com.leoho.buyledger.ui.designsystem.BLScreen
import com.leoho.buyledger.ui.designsystem.BLScreenLeading
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing
import java.time.ZoneId
import java.time.ZoneOffset

/**
 * 匯率工具：把來源幣別的金額換算成新台幣，並列出各幣別的匯率
 *
 * @param content 要顯示的內容
 * @param timeZone 顯示匯率時間的時區
 * @param onIntent 送出畫面的意圖
 * @param onBack 回到更多
 * @param modifier 外部傳入的 modifier
 */
@Composable
fun FxScreen(
    content: FxContent,
    timeZone: ZoneId,
    onIntent: (FxIntent) -> Unit,
    onBack: () -> Unit,
    modifier: Modifier = Modifier,
) {
    BLScreen(
        title = stringResource(R.string.settings_more_label_exchange_rates),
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
            FxStatusBanner(content, timeZone, onRetry = { onIntent(FxIntent.RetryRequested) })
            FxConverterCard(
                content = content,
                onAmountChange = { onIntent(FxIntent.AmountChanged(it)) },
                onCurrencyClick = { onIntent(FxIntent.CurrencyPickerTapped) },
            )
            FxQuickAmounts(content.amount, onSelect = { onIntent(FxIntent.AmountChanged(it)) })
            FxRatesList(content, timeZone)
        }
    }
    FxPickers(content, onIntent)
}

/**
 * 目前開啟的選擇器；開啟時收起鍵盤
 *
 * @param content 目前的選擇器與選項
 * @param onIntent 送出畫面的意圖
 */
@Composable
private fun FxPickers(content: FxContent, onIntent: (FxIntent) -> Unit) {
    val focusManager = LocalFocusManager.current
    LaunchedEffect(content.presentedPicker) {
        if (content.presentedPicker != null) focusManager.clearFocus()
    }
    when (content.presentedPicker) {
        FxPicker.CURRENCY -> CurrencyPicker(
            title = stringResource(R.string.fx_rates_label_select_source_currency),
            currencyCodes = content.availableCurrencyCodes,
            selectedCode = content.fromCurrencyCode,
            onSelect = { onIntent(FxIntent.CurrencySelected(it)) },
            onDismissRequest = { onIntent(FxIntent.PickerDismissed) },
        )

        null -> Unit
    }
}

/** 已經讀到匯率的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun FxScreenPreview() {
    LKTheme { FxScreen(previewContent, ZoneOffset.UTC, onIntent = {}, onBack = {}) }
}

/** 還在讀取、沒有匯率的預覽 */
@PreviewLightDark
@Composable
internal fun FxScreenLoadingPreview() {
    LKTheme { FxScreen(previewContentWithoutRates(isLoading = true), ZoneOffset.UTC, onIntent = {}, onBack = {}) }
}

/** 讀取失敗、沒有匯率的預覽 */
@PreviewLightDark
@Composable
internal fun FxScreenFailedPreview() {
    LKTheme { FxScreen(previewContentWithoutRates(isLoading = false), ZoneOffset.UTC, onIntent = {}, onBack = {}) }
}

/** 預覽用的內容，已經讀到匯率 */
private val previewContent = FxContent(
    isLoading = false,
    loadFailure = null,
    rateEpochMillis = 0,
    rateSource = "Example Rates",
    fromCurrencyCode = "KRW",
    amount = "150000",
    rate = "0.0228",
    convertedTwd = "3420",
    listedRates = listOf(FxListedRate("KRW", "0.0228"), FxListedRate("JPY", "0.2105"), FxListedRate("USD", null)),
    availableCurrencyCodes = listOf("KRW", "JPY", "USD"),
    presentedPicker = null,
)

/**
 * 建立沒有匯率的預覽內容
 *
 * @param isLoading 是否正在讀取；`false` 時是連線失敗
 * @return 換算結果與每個幣別的匯率都沒有內容
 */
private fun previewContentWithoutRates(isLoading: Boolean): FxContent = previewContent.copy(
    isLoading = isLoading,
    loadFailure = if (isLoading) null else NetworkFailure.Transport,
    rateEpochMillis = null,
    rateSource = null,
    rate = null,
    convertedTwd = null,
    listedRates = previewContent.listedRates.map { it.copy(rate = null) },
)
