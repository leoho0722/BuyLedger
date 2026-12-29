package com.leoho.buyledger.ui.designsystem

import androidx.compose.animation.AnimatedVisibility
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.RowScope
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.rotate
import androidx.compose.ui.focus.FocusRequester
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.takeOrElse
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.LiveRegionMode
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.semantics.clearAndSetSemantics
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.liveRegion
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.semantics.stateDescription
import androidx.compose.ui.text.input.ImeAction
import androidx.compose.ui.text.style.TextAlign
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKIcons
import io.github.leoho0722.leokit.components.LKMenuItem
import io.github.leoho0722.leokit.components.LKSpinner
import io.github.leoho0722.leokit.components.LKToggle
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing

/** 展開時箭頭旋轉的角度 */
private const val EXPANDED_ROTATION = 180f

/**
 * 只顯示名稱與值的一列，朗讀成一個元素
 *
 * @param label 名稱
 * @param value 值；讀不到時由呼叫端傳入「—」
 * @param modifier 套用在整列的 modifier
 * @param isLoading 是否正在取得這一列的內容；是的話在值後面顯示進度圈，並朗讀「載入中」
 */
@Composable
fun BLValueRow(
    label: String,
    value: String,
    modifier: Modifier = Modifier,
    isLoading: Boolean = false,
) {
    val loading = stringResource(R.string.common_action_label_loading)
    FormRow(modifier.semantics(mergeDescendants = true) { if (isLoading) stateDescription = loading }) {
        LabelAndValue(label, value, LKTheme.colors.textSecondary)
        if (isLoading) {
            LKSpinner(contentDescription = loading, modifier = Modifier.size(LKSize.iconMd).clearAndSetSemantics {})
        }
    }
}

/**
 * 開啟另一個畫面的一列
 *
 * @param label 名稱
 * @param onClick 使用者點了這一列
 * @param modifier 套用在整列的 modifier
 * @param value 目前的值；沒有時為 `null`
 * @param icon 名稱前面的圖示，只是裝飾
 * @param iconTint 圖示的顏色；沒有指定時使用次要的文字色
 */
@Composable
fun BLNavigationRow(
    label: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    value: String? = null,
    icon: ImageVector? = null,
    iconTint: Color = Color.Unspecified,
) {
    val colors = LKTheme.colors
    FormRow(modifier.clickable(role = Role.Button, onClick = onClick)) {
        if (icon != null) {
            Icon(
                imageVector = icon,
                contentDescription = null,
                modifier = Modifier.size(LKSize.iconLg),
                tint = iconTint.takeOrElse { colors.textSecondary },
            )
        }
        LabelAndValue(label, value, colors.textSecondary)
        RowIcon(LKIcons.Chevron)
    }
}

/**
 * 新增、移除內容或開啟網頁的一列，整列都可以點擊
 *
 * @param label 顯示的文字
 * @param icon 文字前面的圖示，只是裝飾
 * @param onClick 使用者點了這一列
 * @param modifier 套用在整列的 modifier
 * @param enabled 是否可以點擊
 * @param isDestructive 是否會移除內容，使用危險色
 * @param description 朗讀的名稱；和 [label] 相同時為 `null`
 */
@Composable
fun BLActionRow(
    label: String,
    icon: ImageVector,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
    isDestructive: Boolean = false,
    description: String? = null,
) {
    val color = when {
        !enabled -> LKTheme.colors.textDisabled
        isDestructive -> LKTheme.colors.dangerInk
        else -> LKTheme.colors.brandInk
    }
    FormRow(
        modifier
            .clickable(enabled, role = Role.Button, onClick = onClick)
            .semantics { if (description != null) contentDescription = description },
    ) {
        Icon(icon, contentDescription = null, Modifier.size(LKSize.iconMd), tint = color)
        Text(label, color = color, style = LKTheme.typography.body)
    }
}

/**
 * 有開關的一列，點擊名稱、開關與兩者之間都可以切換；左右與上下的邊距不能點擊，停用時名稱不會變淡
 *
 * @param label 名稱
 * @param isOn 是否開啟
 * @param onChange 使用者切換時呼叫
 * @param modifier 套用在整列的 modifier
 * @param enabled 是否可以切換
 */
@Composable
fun BLToggleRow(
    label: String,
    isOn: Boolean,
    onChange: (Boolean) -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
) {
    LKToggle(
        checked = isOn,
        onCheckedChange = onChange,
        modifier = modifier.padding(horizontal = LKSpacing.spacing16, vertical = LKSpacing.spacing4),
        label = label,
        enabled = enabled,
    )
}

/**
 * 顯示目前的值，點選後在原地開啟單選的選單；選擇目前的值時不回報
 *
 * @param T 選項的型別
 * @param label 名稱
 * @param options 全部選項；可以是空的，這時不能點選
 * @param selected 目前的值，不一定要在 [options] 裡
 * @param displayName 選項顯示的名稱
 * @param onSelect 使用者選了另一個值
 * @param modifier 套用在整列的 modifier
 * @param enabled 是否可以點選
 */
@Composable
fun <T> BLMenuRow(
    label: String,
    options: List<T>,
    selected: T,
    displayName: (T) -> String,
    onSelect: (T) -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
) {
    var isExpanded by remember { mutableStateOf(false) }
    val isEnabled = enabled && options.isNotEmpty()
    Box(modifier) {
        FormRow(Modifier.clickable(isEnabled, role = Role.DropdownList) { isExpanded = true }) {
            LabelAndValue(label, displayName(selected), LKTheme.colors.textSecondary, isEnabled)
            RowIcon(BLIcons.UpDown)
        }
        // 選單對齊列的右側，靠近目前的值
        Box(Modifier.align(Alignment.BottomEnd)) {
            BLMenu(
                isExpanded = isExpanded,
                items = options.map { option ->
                    val isCurrent = isSameOption(option, selected)
                    LKMenuItem.Action(
                        label = displayName(option),
                        onSelect = { if (!isCurrent) onSelect(option) },
                        isChecked = isCurrent,
                    )
                },
                onClose = { isExpanded = false },
            )
        }
    }
}

/**
 * 顯示目前的選擇，點選後由呼叫端開啟選擇器
 *
 * @param label 名稱
 * @param value 目前的選擇；沒有選擇時為 `null`
 * @param placeholder 沒有選擇時顯示的文字
 * @param onClick 使用者點了這一列
 * @param modifier 套用在整列的 modifier
 * @param enabled 是否可以點選
 */
@Composable
fun BLSelectionRow(
    label: String,
    value: String?,
    placeholder: String,
    onClick: () -> Unit,
    modifier: Modifier = Modifier,
    enabled: Boolean = true,
) {
    val colors = LKTheme.colors
    FormRow(modifier.clickable(enabled, role = Role.Button, onClick = onClick)) {
        LabelAndValue(
            label = label,
            value = value ?: placeholder,
            valueColor = if (value == null) colors.textSecondary else colors.textPrimary,
            isEnabled = enabled,
        )
        RowIcon(LKIcons.Chevron)
    }
}

/**
 * 名稱在左、數字欄位在右的一列，大字級改成上下排列；參數的用法見 [BLNumberField]
 *
 * @param label 名稱，也是欄位朗讀的名稱
 * @param value 正規化的十進位字串
 * @param onValueChange 使用者輸入時呼叫
 * @param modifier 套用在整列的 modifier
 * @param fractionDigits 顯示的小數位數
 * @param unit 接在數字後面的單位
 * @param enabled 是否可以輸入
 * @param imeAction 鍵盤的動作鍵
 * @param focusRequester 由呼叫端要求焦點時使用
 */
@Composable
fun BLNumberRow(
    label: String,
    value: String,
    onValueChange: (String) -> Unit,
    modifier: Modifier = Modifier,
    fractionDigits: IntRange = 0..0,
    unit: String? = null,
    enabled: Boolean = true,
    imeAction: ImeAction = ImeAction.Done,
    focusRequester: FocusRequester? = null,
) {
    /** 名稱，由欄位朗讀 */
    @Composable
    fun Label(labelModifier: Modifier) {
        Text(
            text = label,
            modifier = labelModifier.clearAndSetSemantics {},
            color = LKTheme.colors.textPrimary,
            style = LKTheme.typography.body,
        )
    }

    /** 數字欄位 */
    @Composable
    fun Field(fieldModifier: Modifier) {
        BLNumberField(
            value = value,
            onValueChange = onValueChange,
            label = label,
            modifier = fieldModifier,
            fractionDigits = fractionDigits,
            unit = unit,
            enabled = enabled,
            textStyle = LKTheme.typography.body,
            imeAction = imeAction,
            focusRequester = focusRequester,
        )
    }

    val rowModifier = modifier.padding(horizontal = LKSpacing.spacing16, vertical = LKSpacing.spacing8)
    if (usesStackedLayout()) {
        Column(rowModifier.fillMaxWidth(), verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4)) {
            Label(Modifier)
            Field(Modifier.fillMaxWidth())
        }
    } else {
        Row(
            modifier = rowModifier.fillMaxWidth(),
            horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing12),
            verticalAlignment = Alignment.CenterVertically,
        ) {
            Label(Modifier.weight(1f))
            Field(Modifier.weight(1f))
        }
    }
}

/**
 * 可以展開的一列；點選標題展開或收合，狀態會朗讀
 *
 * @param isExpanded 是否展開
 * @param onToggle 使用者點了標題
 * @param modifier 套用在標題與內容外層的 modifier
 * @param header 標題的內容，箭頭由元件加在最後面
 * @param content 展開後顯示的內容
 */
@Composable
fun BLExpandableRow(
    isExpanded: Boolean,
    onToggle: () -> Unit,
    modifier: Modifier = Modifier,
    header: @Composable RowScope.() -> Unit,
    content: @Composable ColumnScope.() -> Unit,
) {
    val expansion = stringResource(
        if (isExpanded) R.string.orders_filter_label_group_expanded else R.string.orders_filter_label_group_collapsed,
    )
    val rotation by animateFloatAsState(if (isExpanded) EXPANDED_ROTATION else 0f, label = "BLExpandableRow")
    Column(modifier.fillMaxWidth()) {
        FormRow(
            Modifier
                .clickable(role = Role.Button, onClick = onToggle)
                .semantics { stateDescription = expansion },
        ) {
            Row(
                modifier = Modifier.weight(1f),
                horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing12),
                verticalAlignment = Alignment.CenterVertically,
                content = header,
            )
            RowIcon(LKIcons.ChevronDown, Modifier.rotate(rotation))
        }
        AnimatedVisibility(visible = isExpanded) { Column(Modifier.fillMaxWidth(), content = content) }
    }
}

/**
 * 表單裡的訊息，可以附一個按鈕
 *
 * @param text 訊息
 * @param modifier 套用在整列的 modifier
 * @param isError 是否是錯誤；`true` 時使用危險色，出現時會朗讀
 * @param actionLabel 按鈕的文字；沒有按鈕時為 `null`
 * @param onAction 使用者點了按鈕
 */
@Composable
fun BLFormMessage(
    text: String,
    modifier: Modifier = Modifier,
    isError: Boolean = true,
    actionLabel: String? = null,
    onAction: () -> Unit = {},
) {
    val color = if (isError) LKTheme.colors.dangerInk else LKTheme.colors.textSecondary
    Column(
        modifier = modifier.fillMaxWidth().formRowPadding(),
        verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4),
    ) {
        Row(
            modifier = Modifier.semantics(mergeDescendants = true) {
                if (isError) liveRegion = LiveRegionMode.Polite
            },
            horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing8),
        ) {
            if (isError) Icon(LKIcons.Alert, contentDescription = null, Modifier.size(LKSize.iconMd), tint = color)
            Text(text, color = color, style = LKTheme.typography.subhead)
        }
        if (actionLabel != null) BLPlainButton(actionLabel, onClick = onAction)
    }
}

/**
 * 表單一列的外框：至少 48dp 高，左右有邊距
 *
 * @param modifier 點擊等行為，涵蓋整列
 * @param content 由左到右的內容
 */
@Composable
private fun FormRow(modifier: Modifier, content: @Composable RowScope.() -> Unit) {
    Row(
        modifier = modifier
            .fillMaxWidth()
            .defaultMinSize(minHeight = LKSize.tapMinAndroid)
            .formRowPadding(),
        horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing12),
        verticalAlignment = Alignment.CenterVertically,
        content = content,
    )
}

/**
 * 名稱與值，佔滿一列剩下的寬度；標準字級左右排列，大字級上下排列，兩者都可以換行
 *
 * @param label 名稱
 * @param value 值；沒有時為 `null`
 * @param valueColor 值的顏色
 * @param isEnabled 是否可以操作
 */
@Composable
private fun RowScope.LabelAndValue(
    label: String,
    value: String?,
    valueColor: Color,
    isEnabled: Boolean = true,
) {
    val style = LKTheme.typography.body
    val labelColor = if (isEnabled) LKTheme.colors.textPrimary else LKTheme.colors.textDisabled
    val currentValueColor = if (isEnabled) valueColor else LKTheme.colors.textDisabled
    when {
        value == null -> Text(label, Modifier.weight(1f), color = labelColor, style = style)

        usesStackedLayout() -> Column(
            modifier = Modifier.weight(1f),
            verticalArrangement = Arrangement.spacedBy(LKSpacing.spacing4),
        ) {
            Text(label, color = labelColor, style = style)
            Text(value, color = currentValueColor, style = style)
        }

        else -> LabelValueLayout(
            label = { Text(label, color = labelColor, style = style) },
            value = { Text(value, color = currentValueColor, textAlign = TextAlign.End, style = style) },
            modifier = Modifier.weight(1f),
        )
    }
}

/**
 * 列最後面說明可以點選的圖示，只是裝飾
 *
 * @param icon 圖示
 * @param modifier 套用在圖示的 modifier
 */
@Composable
private fun RowIcon(icon: ImageVector, modifier: Modifier = Modifier) {
    Icon(icon, contentDescription = null, modifier.size(LKSize.iconMd), tint = LKTheme.colors.textTertiary)
}

/** 各種列的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun BLFormRowsPreview() {
    LKTheme {
        BLFormSection(modifier = Modifier.padding(LKSpacing.spacing16)) {
            BLValueRow("訂單編號", "A-1024")
            BLValueRow("模型", "Claude Sonnet 5.6", isLoading = true)
            BLNavigationRow(
                label = "匯率",
                onClick = {},
                value = "JPY",
                icon = BLIcons.CurrencyExchange,
                iconTint = LedgerPalette.current.green,
            )
            BLActionRow("新增費用", LKIcons.Plus, onClick = {})
            BLActionRow("清除金鑰", BLIcons.Trash, onClick = {}, isDestructive = true)
            BLToggleRow("已經對帳", isOn = true, onChange = {})
            BLMenuRow("語言", listOf("中文", "English"), selected = "中文", displayName = { it }, onSelect = {})
            BLSelectionRow("付款方式", value = null, placeholder = "未選擇", onClick = {})
            BLNumberRow("收款金額", value = "2500", onValueChange = {})
            BLExpandableRow(isExpanded = true, onToggle = {}, header = { Text("可勾選 3 筆") }) {
                BLValueRow("王小明", "NT$2,500")
            }
            BLFormMessage("付款方式讀取失敗", actionLabel = "重試")
        }
    }
}
