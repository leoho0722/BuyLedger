package com.leoho.buyledger.ui.designsystem

import androidx.compose.foundation.background
import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.defaultMinSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.selection.selectable
import androidx.compose.foundation.selection.toggleable
import androidx.compose.material3.Icon
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.saveable.rememberSaveable
import androidx.compose.runtime.saveable.rememberSaveableStateHolder
import androidx.compose.runtime.setValue
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.vector.ImageVector
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKEmptyState
import io.github.leoho0722.leokit.components.LKIcons
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing
import kotlin.math.roundToInt

/** 圖示的基線離上緣的距離，佔圖示高度的比例；勾選的最低點大約在這裡 */
private const val ICON_BASELINE_RATIO = 0.8f

/**
 * 選擇的方式與目前的選擇
 *
 * @param T 選項的型別
 */
sealed interface OptionSelection<T> {

    /**
     * 單選；點選後只回報，由呼叫端的狀態關閉
     *
     * @param T 選項的型別
     * @property selected 目前的選擇；沒有時為 `null`
     * @property onSelect 使用者選了一個選項，包含目前的選擇
     */
    data class Single<T>(val selected: T?, val onSelect: (T) -> Unit) : OptionSelection<T>

    /**
     * 複選；標題列右邊有「完成」
     *
     * @param T 選項的型別
     * @property selected 目前的選擇
     * @property onToggle 使用者勾選或取消一個選項
     * @property onDone 使用者按了完成
     */
    data class Multiple<T>(
        val selected: Set<T>,
        val onToggle: (T) -> Unit,
        val onDone: () -> Unit,
    ) : OptionSelection<T>
}

/**
 * 選擇器的搜尋列
 *
 * @param T 選項的型別
 * @property placeholder 搜尋列的提示
 * @property terms 顯示的名稱以外，還可以找到選項的文字
 */
class OptionSearch<T>(val placeholder: String, val terms: (T) -> List<String>)

/**
 * 沒有選項或沒有符合搜尋的選項時顯示的說明
 *
 * @property title 標題
 * @property message 使用者可以怎麼做
 */
class OptionEmptyState(val title: String, val message: String)

/**
 * 不選擇任何選項的一列，例如「未選擇」
 *
 * @property label 顯示的名稱
 * @property isSelected 目前是否沒有選擇
 * @property onClick 使用者點了這一列
 */
class OptionClear(
    val label: String,
    val isSelected: Boolean,
    val onClick: () -> Unit,
)

/**
 * 新增選項的一列
 *
 * @property label 顯示的名稱
 * @property onClick 使用者點了這一列
 */
class OptionAddition(val label: String, val onClick: () -> Unit)

/**
 * 以 sheet 顯示的選擇器；由上而下是搜尋列、新增、不選擇與全部選項
 *
 * 在組成中就會顯示，由呼叫端的狀態決定要不要呼叫。搜尋不影響新增與不選擇這兩列
 *
 * @param T 選項的型別，[isSameOption] 決定是不是同一個
 * @param title 標題
 * @param options 依顯示順序的選項
 * @param displayName 選項顯示的名稱，也可以搜尋
 * @param selection 選擇的方式與目前的選擇
 * @param emptyState 沒有選項可以顯示時的說明
 * @param onDismissRequest 使用者沒有完成選擇就關閉；選定之後不呼叫
 * @param search 搜尋列；沒有時為 `null`
 * @param clear 不選擇的一列；沒有時為 `null`
 * @param addition 新增的一列；沒有時為 `null`
 */
@Composable
fun <T : Any> BLOptionPicker(
    title: String,
    options: List<T>,
    displayName: (T) -> String,
    selection: OptionSelection<T>,
    emptyState: OptionEmptyState,
    onDismissRequest: () -> Unit,
    search: OptionSearch<T>? = null,
    clear: OptionClear? = null,
    addition: OptionAddition? = null,
) {
    var query by rememberSaveable { mutableStateOf("") }
    SheetContainer(
        savedContent = rememberSaveableStateHolder(),
        isOpen = true,
        isDismissBlocked = false,
        // 搜尋的結果變少時，sheet 的高度不跳動
        isFullHeight = search != null,
        onDismissRequest = onDismissRequest,
        onHidden = {},
    ) {
        SheetHeader(
            title = title,
            closeLabel = stringResource(R.string.common_action_cancel),
            onClose = onDismissRequest,
            confirm = when (selection) {
                is OptionSelection.Single -> null

                is OptionSelection.Multiple -> BLSheetAction(
                    label = stringResource(R.string.common_action_button_done),
                    isEnabled = true,
                    onClick = selection.onDone,
                )
            },
        )
        if (search != null) {
            BLSearchField(
                query = query,
                onQueryChange = { query = it },
                placeholder = search.placeholder,
                modifier = Modifier.padding(horizontal = LKSpacing.spacing16, vertical = LKSpacing.spacing8),
            )
        }
        OptionList(
            options = matchingOptions(options, query) { listOf(displayName(it)) + search?.terms?.invoke(it).orEmpty() },
            displayName = displayName,
            selection = selection,
            emptyState = emptyState,
            clear = clear,
            addition = addition,
            modifier = Modifier.weight(1f, fill = false),
        )
    }
}

/**
 * 選擇器的清單
 *
 * @param T 選項的型別
 * @param options 符合搜尋的選項
 * @param displayName 選項顯示的名稱
 * @param selection 選擇的方式與目前的選擇
 * @param emptyState [options] 是空的時候的說明
 * @param clear 不選擇的一列
 * @param addition 新增的一列
 * @param modifier 限制高度的 modifier
 */
@Composable
private fun <T : Any> OptionList(
    options: List<T>,
    displayName: (T) -> String,
    selection: OptionSelection<T>,
    emptyState: OptionEmptyState,
    clear: OptionClear?,
    addition: OptionAddition?,
    modifier: Modifier = Modifier,
) {
    LazyColumn(modifier.fillMaxWidth()) {
        if (addition != null) {
            item(key = "addition", contentType = "addition") {
                OptionRow(
                    label = addition.label,
                    modifier = Modifier.clickable(role = Role.Button, onClick = addition.onClick),
                    color = LKTheme.colors.brand,
                    leadingIcon = LKIcons.Plus,
                )
                BLRowDivider(startIndent = LKSpacing.spacing20)
            }
        }
        if (clear != null) {
            item(key = "clear", contentType = "option") {
                OptionRow(
                    label = clear.label,
                    modifier = Modifier.selectable(clear.isSelected, role = Role.RadioButton, onClick = clear.onClick),
                    isSelected = clear.isSelected,
                )
                if (options.isNotEmpty()) BLRowDivider(startIndent = LKSpacing.spacing20)
            }
        }
        if (options.isEmpty()) {
            item(key = "empty", contentType = "empty") {
                LKEmptyState(emptyState.title, message = emptyState.message, icon = BLIcons.Tray)
            }
        }
        itemsIndexed(options, contentType = { _, _ -> "option" }) { index, option ->
            val isSelected = selection.contains(option)
            OptionRow(
                label = displayName(option),
                modifier = when (selection) {
                    is OptionSelection.Single -> Modifier.selectable(isSelected, role = Role.RadioButton) {
                        selection.onSelect(option)
                    }

                    is OptionSelection.Multiple -> Modifier.toggleable(isSelected, role = Role.Checkbox) {
                        selection.onToggle(option)
                    }
                },
                isSelected = isSelected,
            )
            if (index < options.lastIndex) BLRowDivider(startIndent = LKSpacing.spacing20)
        }
    }
}

/**
 * 是否是目前的選擇
 *
 * @param T 選項的型別
 * @receiver 目前的選擇
 * @param option 一個選項
 * @return 已經選擇時為 `true`
 */
private fun <T> OptionSelection<T>.contains(option: T): Boolean = when (this) {
    is OptionSelection.Single -> isSameOption(selected, option)
    is OptionSelection.Multiple -> selected.any { isSameOption(it, option) }
}

/**
 * 選擇器的一列，選取時最後面有勾選圖示；選取的狀態由 [modifier] 朗讀
 *
 * 名稱換行時，圖示對齊第一行
 *
 * @param label 顯示的名稱，放不下時換行
 * @param modifier 點擊與選取的行為
 * @param isSelected 是否選取
 * @param color 文字與前方圖示的顏色
 * @param leadingIcon 名稱前面的圖示；沒有時為 `null`
 */
@Composable
private fun OptionRow(
    label: String,
    modifier: Modifier,
    isSelected: Boolean = false,
    color: Color = LKTheme.colors.textPrimary,
    leadingIcon: ImageVector? = null,
) {
    Row(
        modifier = modifier
            .fillMaxWidth()
            .defaultMinSize(minHeight = LKSize.tapMinAndroid)
            .padding(horizontal = LKSpacing.spacing20, vertical = LKSpacing.spacing12),
        horizontalArrangement = Arrangement.spacedBy(LKSpacing.spacing12),
    ) {
        val iconModifier = Modifier
            .size(LKSize.iconMd)
            .alignBy { (it.measuredHeight * ICON_BASELINE_RATIO).roundToInt() }
        if (leadingIcon != null) Icon(leadingIcon, contentDescription = null, iconModifier, tint = color)
        Text(label, Modifier.weight(1f).alignByBaseline(), color = color, style = LKTheme.typography.body)
        if (isSelected) Icon(LKIcons.Check, contentDescription = null, iconModifier, tint = LKTheme.colors.brand)
    }
}

/** 單選清單的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun BLOptionPickerPreview() {
    LKTheme {
        Column(Modifier.background(LKTheme.colors.bgSurface)) {
            SheetHeader("商品類別", closeLabel = "取消", onClose = {})
            OptionList(
                options = listOf("飾品", "食品", "衣服與鞋子"),
                displayName = { it },
                selection = OptionSelection.Single(selected = "食品", onSelect = {}),
                emptyState = OptionEmptyState("沒有類別", "請先新增"),
                clear = OptionClear("未選擇", isSelected = false, onClick = {}),
                addition = OptionAddition("新增類別", onClick = {}),
            )
        }
    }
}

/** 複選而且沒有符合的選項的預覽 */
@PreviewLightDark
@Composable
private fun BLOptionPickerEmptyPreview() {
    LKTheme {
        OptionList(
            options = emptyList<String>(),
            displayName = { it },
            selection = OptionSelection.Multiple(selected = emptySet(), onToggle = {}, onDone = {}),
            emptyState = OptionEmptyState("沒有符合的訂單來源", "換個關鍵字再試一次"),
            clear = null,
            addition = null,
        )
    }
}
