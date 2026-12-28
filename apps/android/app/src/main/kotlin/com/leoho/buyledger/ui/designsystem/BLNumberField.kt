package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.background
import androidx.compose.foundation.border
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.text.BasicTextField
import androidx.compose.foundation.text.KeyboardOptions
import androidx.compose.material3.LocalTextStyle
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.SideEffect
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.graphics.SolidColor
import androidx.compose.ui.graphics.takeOrElse
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.TextStyle
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.input.KeyboardType
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.tokens.LKShapes
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing

/** 欄位是空的時候顯示的提示，和 iOS 相同 */
private const val DEFAULT_PLACEHOLDER = "0"

/**
 * 數字欄位；取得焦點時清空，沒有輸入就離開時還原，規則見 [NumberFieldDraft]
 *
 * 旋轉後保留輸入中的文字與焦點；按下鍵盤的動作鍵會收起鍵盤，「下一個」則移到下一個欄位
 *
 * @param value 正規化的十進位字串；讀不懂時顯示「—」，而且不能編輯
 * @param onValueChange 使用者輸入時呼叫，參數是正規化的十進位字串
 * @param label 朗讀的名稱，不顯示在畫面上
 * @param modifier 套用在欄位的 modifier，寬度由它決定
 * @param fractionDigits 顯示的小數位數，由最少到最多；最多 0 位時使用沒有小數點的鍵盤
 * @param unit 接在數字後面的單位，例如「%」
 * @param enabled 是否可以輸入
 * @param textStyle 數字的樣式；沒有指定顏色時使用主要的文字色
 * @param textAlign 數字對齊的一側
 * @param imeAction 鍵盤的動作鍵
 * @param focusRequester 由呼叫端要求焦點時使用
 * @param placeholder 欄位是空的時候顯示的提示
 */
@Composable
fun BLNumberField(
    value: String,
    onValueChange: (String) -> Unit,
    label: String,
    modifier: Modifier = Modifier,
    fractionDigits: IntRange = 0..0,
    unit: String? = null,
    enabled: Boolean = true,
    textStyle: TextStyle = LocalTextStyle.current,
    textAlign: TextAlign = TextAlign.End,
    imeAction: ImeAction = ImeAction.Done,
    focusRequester: FocusRequester? = null,
    placeholder: String = DEFAULT_PLACEHOLDER,
) {
    val state = rememberNumberInputState(value, fractionDigits)
    SideEffect {
        state.fractionDigitsChanged(fractionDigits)
        state.receive(value)
    }
    val requester = focusRequester ?: remember { FocusRequester() }
    val isEditable = enabled && value.toBigDecimalOrNull() != null
    val colors = LKTheme.colors
    val textColor = if (isEditable) textStyle.color.takeOrElse { colors.textPrimary } else colors.textDisabled

    BasicTextField(
        value = state.fieldValue,
        onValueChange = { newValue -> state.edit(newValue)?.let(onValueChange) },
        modifier = modifier
            .inputFocus(state, requester)
            .semantics {
                contentDescription = label
                declareContentType(null)
                if (unit != null) stateDescription = unit
            },
        enabled = isEditable,
        textStyle = textStyle.copy(color = textColor, textAlign = textAlign),
        keyboardOptions = KeyboardOptions(
            autoCorrectEnabled = false,
            keyboardType = if (fractionDigits.last == 0) KeyboardType.Number else KeyboardType.Decimal,
            imeAction = imeAction,
        ),
        keyboardActions = dismissingKeyboardActions(),
        singleLine = true,
        cursorBrush = SolidColor(colors.brand),
        decorationBox = { innerTextField ->
            Box(
                modifier = Modifier
                    .defaultMinSize(minWidth = LKSize.tapMinAndroid, minHeight = LKSize.tapMinAndroid)
                    .background(if (isEditable) colors.bgSurface else colors.bgSubtle, LKShapes.md)
                    .border(
                        width = if (state.isFocused) LKSize.focusRingW else LKSize.hairline,
                        color = when {
                            !isEditable -> colors.borderSubtle
                            state.isFocused -> colors.borderFocus
                            else -> colors.borderControl
                        },
                        shape = LKShapes.md,
                    )
                    .padding(horizontal = LKSpacing.spacing12, vertical = LKSpacing.spacing8),
                contentAlignment = Alignment.CenterStart,
            ) {
                Row(horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing4)) {
                    Box(Modifier.weight(1f).alignByBaseline(), propagateMinConstraints = true) {
                        if (state.fieldValue.text.isEmpty()) {
                            Text(
                                text = placeholder,
                                modifier = Modifier.clearAndSetSemantics {},
                                color = colors.textTertiary,
                                textAlign = textAlign,
                                maxLines = 1,
                                style = textStyle,
                            )
                        }
                        innerTextField()
                    }
                    if (unit != null) {
                        // 單位由欄位朗讀
                        Text(
                            text = unit,
                            modifier = Modifier.alignByBaseline().clearAndSetSemantics {},
                            color = colors.textSecondary,
                            maxLines = 1,
                            style = textStyle,
                        )
                    }
                }
            }
        },
    )
}

/** 金額、有單位、讀不懂與停用的預覽 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
private fun BLNumberFieldPreview() {
    var amount by remember { mutableStateOf("2500") }
    LKTheme {
        Column(Modifier.padding(LKSpacing.spacing16), verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing12)) {
            BLNumberField(amount, onValueChange = { amount = it }, label = "收款金額", Modifier.fillMaxWidth())
            BLNumberField(
                value = "3.5",
                onValueChange = {},
                label = "手續費",
                modifier = Modifier.fillMaxWidth(),
                fractionDigits = 0..2,
                unit = "%",
                textStyle = LKTheme.typography.body,
            )
            BLNumberField("", onValueChange = {}, label = "讀不懂的金額", Modifier.fillMaxWidth())
            BLNumberField("80000", onValueChange = {}, label = "月目標", Modifier.fillMaxWidth(), enabled = false)
        }
    }
}
