package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.relocation.BringIntoViewRequester
import androidx.compose.foundation.relocation.bringIntoViewRequester
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.Icon
import androidx.compose.material3.OutlinedTextField
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.autofill.ContentType
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.error
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.input.PasswordVisualTransformation
import androidx.compose.ui.text.input.VisualTransformation
import androidx.compose.ui.tooling.preview.PreviewLightDark
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKIcons
import io.github.leoho0722.leokit.tokens.LKShapes
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 有標題的文字欄位，標題在輸入框上方
 *
 * 輸入中的文字與組字由欄位持有，注音輸入不會中斷；取得焦點時游標在最後，旋轉後保留焦點
 *
 * 單行的欄位按下鍵盤的動作鍵會收起鍵盤，沒有指定動作時是「完成」；有 [onDone] 時接著呼叫它
 *
 * @param value 欄位的值；由其他地方改變時取代輸入中的文字
 * @param onValueChange 使用者改了文字時呼叫，參數是改完後的整段文字
 * @param label 標題，也是朗讀的名稱
 * @param modifier 套用在標題、輸入框與說明外層的 modifier
 * @param placeholder 沒有輸入時顯示的提示
 * @param keyboardOptions 鍵盤的種類、動作鍵與大小寫
 * @param isSecret 是否隱藏內容，也不提供自動校正；內容不寫進保存的畫面狀態，所以 [value] 要在旋轉後仍保留
 * @param minLines 至少顯示的行數
 * @param maxLines 最多顯示的行數，超過時可以捲動；大於 1 時可以換行
 * @param focusRequester 由呼叫端要求焦點時使用
 * @param enabled 是否可以輸入
 * @param supportingText 輸入框下方的說明
 * @param isError 是否以錯誤的樣式顯示；[supportingText] 會當成錯誤訊息朗讀，出現時整個欄位捲動到看得到的位置
 * @param trailing 輸入框最後面的按鈕或圖示
 * @param contentType 系統可以自動填入的內容，例如姓名；沒有指定時不提供自動填入
 * @param onDone 使用者按了鍵盤的「完成」，這時鍵盤已經收起；只要收起鍵盤時為 `null`
 */
@Composable
fun BLTextField(
    value: String,
    onValueChange: (String) -> Unit,
    label: String,
    modifier: Modifier = Modifier,
    placeholder: String? = null,
    keyboardOptions: KeyboardOptions = KeyboardOptions.Default,
    isSecret: Boolean = false,
    minLines: Int = 1,
    maxLines: Int = 1,
    focusRequester: FocusRequester? = null,
    enabled: Boolean = true,
    supportingText: String? = null,
    isError: Boolean = false,
    trailing: (@Composable () -> Unit)? = null,
    contentType: ContentType? = null,
    onDone: (() -> Unit)? = null,
) {
    val state = rememberTextInputState(value, isSecret)
    SideEffect { state.receive(value) }
    val requester = focusRequester ?: remember { FocusRequester() }
    val lineLimit = maxLines.coerceAtLeast(minLines)
    val fieldRequester = remember { BringIntoViewRequester() }
    val messageRequester = remember { BringIntoViewRequester() }
    BringIntoViewOnChange(supportingText.takeIf { isError }, fieldRequester, messageRequester)

    Column(
        modifier = modifier.bringIntoViewRequester(fieldRequester),
        verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4),
    ) {
        // 輸入框會朗讀標題，不重複朗讀
        Text(
            text = label,
            modifier = Modifier.clearAndSetSemantics {},
            color = LKTheme.colors.textSecondary,
            style = LKTheme.typography.subhead,
        )
        OutlinedTextField(
            value = state.fieldValue,
            onValueChange = { newValue -> state.edit(newValue)?.let(onValueChange) },
            modifier = Modifier
                .fillMaxWidth()
                .defaultMinSize(minHeight = LKSize.tapMinAndroid)
                .inputFocus(state, requester)
                .reportOwnScroll()
                .semantics {
                    contentDescription = label
                    declareContentType(contentType)
                    if (isError && supportingText != null) error(supportingText)
                },
            enabled = enabled,
            textStyle = LKTheme.typography.body,
            placeholder = placeholder?.let { { Text(it, style = LKTheme.typography.body) } },
            trailingIcon = trailing,
            isError = isError,
            visualTransformation = if (isSecret) PasswordVisualTransformation() else VisualTransformation.None,
            keyboardOptions = keyboardOptions.adjusted(isSecret = isSecret, isSingleLine = lineLimit == 1),
            keyboardActions = dismissingKeyboardActions(onDone),
            singleLine = lineLimit == 1,
            maxLines = lineLimit,
            minLines = minLines,
            shape = LKShapes.md,
            colors = inputFieldColors(),
        )
        if (supportingText != null) {
            SupportingText(supportingText, isError, Modifier.bringIntoViewRequester(messageRequester))
        }
    }
}

/**
 * 輸入框下方的說明；是錯誤時加上圖示，出現時朗讀
 *
 * @param text 說明
 * @param isError 是否是錯誤訊息
 * @param modifier 套用在整段說明的 modifier
 */
@Composable
private fun SupportingText(
    text: String,
    isError: Boolean,
    modifier: Modifier = Modifier,
) {
    val color = if (isError) LKTheme.colors.dangerInk else LKTheme.colors.textSecondary
    Row(
        modifier = modifier.semantics(mergeDescendants = true) {
            if (isError) liveRegion = LiveRegionMode.Polite
        },
        horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing4),
    ) {
        if (isError) {
            Icon(LKIcons.Alert, contentDescription = null, Modifier.size(LKSize.iconSm), tint = color)
        }
        Text(text, color = color, style = LKTheme.typography.footnote)
    }
}

/**
 * 補上沒有指定的鍵盤選項
 *
 * @receiver 呼叫端指定的選項
 * @param isSecret 是否隱藏內容
 * @param isSingleLine 是否只有一行
 * @return 單行時有「完成」，隱藏內容時使用密碼鍵盤而且不校正
 */
private fun KeyboardOptions.adjusted(isSecret: Boolean, isSingleLine: Boolean): KeyboardOptions {
    val action = if (isSingleLine && imeAction == ImeAction.Unspecified) ImeAction.Done else imeAction
    return if (isSecret) {
        copy(autoCorrectEnabled = false, keyboardType = KeyboardType.Password, imeAction = action)
    } else {
        copy(imeAction = action)
    }
}

/** 一般、錯誤、多行與停用的預覽 */
@PreviewLightDark
@Composable
private fun BLTextFieldPreview() {
    var name by remember { mutableStateOf("王小明") }
    LKTheme {
        Column(Modifier.padding(LKSpacing.spacing16), verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing16)) {
            BLTextField(name, onValueChange = { name = it }, label = "客戶名稱")
            BLTextField("", onValueChange = {}, label = "開團名稱", placeholder = "例如：東京五月團")
            BLTextField("", onValueChange = {}, label = "備註", minLines = 3, maxLines = 6)
            BLTextField(
                value = "信用卡",
                onValueChange = {},
                label = "付款方式名稱",
                supportingText = "已經有相同的名稱",
                isError = true,
            )
            BLTextField("abc123", onValueChange = {}, label = "金鑰", isSecret = true, enabled = false)
        }
    }
}
