package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.text.KeyboardActionScope
import androidx.compose.foundation.text.KeyboardActions
import androidx.compose.material3.OutlinedTextFieldDefaults
import androidx.compose.material3.TextFieldColors
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberUpdatedState
import androidx.compose.ui.autofill.ContentDataType
import androidx.compose.ui.autofill.ContentType
import androidx.compose.ui.platform.LocalFocusManager
import androidx.compose.ui.semantics.SemanticsPropertyReceiver
import androidx.compose.ui.semantics.contentDataType
import androidx.compose.ui.semantics.contentType
import io.github.leoho0722.leokit.LKTheme

/**
 * 輸入欄位的顏色，和 LeoKit 的 `LKTextField` 相同
 *
 * @return 交給 Material 輸入欄位的顏色
 */
@Composable
internal fun inputFieldColors(): TextFieldColors {
    val colors = LKTheme.colors
    return OutlinedTextFieldDefaults.colors(
        focusedTextColor = colors.textPrimary,
        unfocusedTextColor = colors.textPrimary,
        disabledTextColor = colors.textDisabled,
        errorTextColor = colors.textPrimary,
        focusedContainerColor = colors.bgSurface,
        unfocusedContainerColor = colors.bgSurface,
        disabledContainerColor = colors.bgSubtle,
        errorContainerColor = colors.bgSurface,
        cursorColor = colors.brand,
        errorCursorColor = colors.danger,
        focusedBorderColor = colors.borderFocus,
        unfocusedBorderColor = colors.borderControl,
        disabledBorderColor = colors.borderSubtle,
        errorBorderColor = colors.danger,
        focusedLeadingIconColor = colors.textTertiary,
        unfocusedLeadingIconColor = colors.textTertiary,
        disabledLeadingIconColor = colors.textDisabled,
        errorLeadingIconColor = colors.textTertiary,
        focusedPlaceholderColor = colors.textTertiary,
        unfocusedPlaceholderColor = colors.textTertiary,
        disabledPlaceholderColor = colors.textDisabled,
        errorPlaceholderColor = colors.textTertiary,
    )
}

/**
 * 按下鍵盤的完成、搜尋、前往或傳送時清除焦點，鍵盤也會收起；「下一個」維持系統的行為
 *
 * @param onDone 按下「完成」並清除焦點之後要做的事；沒有時為 `null`
 * @return 交給輸入欄位的動作
 */
@Composable
internal fun dismissingKeyboardActions(onDone: (() -> Unit)? = null): KeyboardActions {
    val focusManager = LocalFocusManager.current
    val currentOnDone by rememberUpdatedState(onDone)
    return remember(focusManager) {
        val dismiss: KeyboardActionScope.() -> Unit = { focusManager.clearFocus() }
        KeyboardActions(
            onDone = {
                // 先收起鍵盤，之後出現的說明才不會被遮住
                focusManager.clearFocus()
                currentOnDone?.invoke()
            },
            onGo = dismiss,
            onSearch = dismiss,
            onSend = dismiss,
        )
    }
}

/**
 * 說明系統可以自動填入的內容；沒有時明確停用，系統才不會誤判成地址等內容
 *
 * @receiver 輸入欄位的語意
 * @param contentType 可以自動填入的內容；不提供自動填入時是 `null`
 */
internal fun SemanticsPropertyReceiver.declareContentType(contentType: ContentType?) {
    if (contentType == null) contentDataType = ContentDataType.None else this.contentType = contentType
}
