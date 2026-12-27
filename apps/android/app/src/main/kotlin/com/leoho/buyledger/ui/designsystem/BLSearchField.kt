package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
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
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKIcons
import io.github.leoho0722.leokit.tokens.LKShapes
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing

/**
 * 搜尋欄；有文字時最後面有清除按鈕，按下鍵盤的搜尋鍵會收起鍵盤並保留文字
 *
 * @param query 搜尋的文字
 * @param onQueryChange 使用者改了文字或清除時呼叫
 * @param placeholder 沒有輸入時顯示的提示，也是朗讀的名稱
 * @param modifier 套用在輸入框的 modifier
 */
@Composable
fun BLSearchField(
    query: String,
    onQueryChange: (String) -> Unit,
    placeholder: String,
    modifier: Modifier = Modifier,
) {
    val state = rememberTextInputState(query, isSecret = false)
    SideEffect { state.receive(query) }
    OutlinedTextField(
        value = state.fieldValue,
        onValueChange = { newValue -> state.edit(newValue)?.let(onQueryChange) },
        modifier = modifier
            .fillMaxWidth()
            .defaultMinSize(minHeight = LKSize.tapMinAndroid)
            .inputFocus(state, remember { FocusRequester() })
            .semantics {
                contentDescription = placeholder
                declareContentType(null)
            },
        textStyle = LKTheme.typography.body,
        placeholder = { Text(placeholder, style = LKTheme.typography.body) },
        leadingIcon = { Icon(LKIcons.Search, contentDescription = null, Modifier.size(LKSize.iconMd)) },
        trailingIcon = if (query.isEmpty()) {
            null
        } else {
            {
                BLIconButton(
                    icon = LKIcons.Close,
                    label = stringResource(R.string.orders_filter_button_clear_search),
                    onClick = { onQueryChange("") },
                    tint = LKTheme.colors.textSecondary,
                )
            }
        },
        keyboardOptions = KeyboardOptions(imeAction = ImeAction.Search),
        keyboardActions = dismissingKeyboardActions(),
        singleLine = true,
        shape = LKShapes.md,
        colors = inputFieldColors(),
    )
}

/** 有文字與沒有文字的預覽 */
@PreviewLightDark
@Composable
private fun BLSearchFieldPreview() {
    var query by remember { mutableStateOf("王小明") }
    LKTheme {
        Column(Modifier.padding(LKSpacing.spacing16), verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing16)) {
            BLSearchField(query, onQueryChange = { query = it }, placeholder = "搜尋")
            BLSearchField("", onQueryChange = {}, placeholder = "搜尋")
        }
    }
}
