package com.leoho.buyledger.ui.components

import androidx.compose.runtime.Composable
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.ui.designsystem.BLOptionPicker
import com.leoho.buyledger.ui.designsystem.OptionEmptyState
import com.leoho.buyledger.ui.designsystem.OptionSearch
import com.leoho.buyledger.ui.designsystem.OptionSelection
import com.leoho.buyledger.ui.format.currencyName
import com.leoho.buyledger.ui.format.currencySearchName
import com.leoho.buyledger.ui.format.currentLocale
import io.github.leoho0722.leokit.LKTheme
import java.util.Locale

/**
 * 選擇一個幣別，匯率、報價、設定的預設幣別與訂單編輯共用
 *
 * 可以用代碼或名稱搜尋。選定時只呼叫 [onSelect]，由呼叫端的狀態關閉
 *
 * @param title 標題，說明選擇的用途
 * @param currencyCodes 依顯示順序的幣別代碼，由服務載入；還沒有載入時顯示需要連線的說明
 * @param selectedCode 目前的幣別代碼；沒有選擇時為 `null`
 * @param onSelect 選定時接收幣別代碼
 * @param onDismissRequest 使用者沒有選擇就關閉時呼叫
 */
@Composable
fun CurrencyPicker(
    title: String,
    currencyCodes: List<String>,
    selectedCode: String?,
    onSelect: (String) -> Unit,
    onDismissRequest: () -> Unit,
) {
    val locale = currentLocale
    BLOptionPicker(
        title = title,
        options = currencyCodes,
        displayName = { currencyName(it, locale) },
        selection = OptionSelection.Single(selectedCode, onSelect),
        emptyState = OptionEmptyState(
            title = stringResource(R.string.orders_edit_label_currencies_available),
            message = stringResource(R.string.orders_edit_message_internet_connection_required),
        ),
        onDismissRequest = onDismissRequest,
        search = OptionSearch(
            placeholder = stringResource(R.string.common_action_action_search),
            terms = { currencySearchTerms(it, locale) },
        ),
    )
}

/**
 * 可以找到一個幣別的文字；英文的選項只顯示代碼，仍然可以用完整的名稱搜尋
 *
 * @param currencyCode ISO 4217 代碼
 * @param locale 畫面使用的語言
 * @return 代碼與完整的名稱；系統沒有名稱時只有代碼
 */
internal fun currencySearchTerms(currencyCode: String, locale: Locale): List<String> =
    listOf(currencyCode, currencySearchName(currencyCode, locale)).filter { it.isNotEmpty() }

/** 已經選擇新台幣的預覽 */
@PreviewLightDark
@Composable
private fun CurrencyPickerPreview() {
    LKTheme {
        CurrencyPicker(
            title = stringResource(R.string.fx_rates_label_select_source_currency),
            currencyCodes = listOf("TWD", "KRW", "JPY", "USD", "CNY"),
            selectedCode = "TWD",
            onSelect = {},
            onDismissRequest = {},
        )
    }
}
