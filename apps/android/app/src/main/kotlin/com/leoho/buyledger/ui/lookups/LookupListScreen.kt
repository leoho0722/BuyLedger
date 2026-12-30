package com.leoho.buyledger.ui.lookups

import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.heightIn
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.runtime.remember
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.res.pluralStringResource
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.ui.designsystem.BLCenteredContent
import com.leoho.buyledger.ui.designsystem.BLDelayedSpinner
import com.leoho.buyledger.ui.designsystem.BLFormMessage
import com.leoho.buyledger.ui.designsystem.BLIconButton
import com.leoho.buyledger.ui.designsystem.BLIcons
import com.leoho.buyledger.ui.designsystem.BLRowDivider
import com.leoho.buyledger.ui.designsystem.BLScreen
import com.leoho.buyledger.ui.designsystem.BLScreenLeading
import com.leoho.buyledger.ui.designsystem.BLSectionHeader
import com.leoho.buyledger.ui.designsystem.cardRow
import com.leoho.buyledger.ui.format.formatCount
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKEmptyState
import io.github.leoho0722.leokit.components.LKIcons
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing

/** 清單每一段內容的寬度與左右邊距，寬的畫面不會拉得太長 */
private val columnModifier: Modifier =
    Modifier.widthIn(max = LKSize.contentMax).fillMaxWidth().padding(horizontal = LKSpacing.spacing16)

/**
 * 主檔清單目前讀到的內容
 *
 * @property items 依顯示順序的項目；名稱可能重複
 * @property hasLoaded 是否讀到過；沒有讀到過時不顯示筆數與空狀態
 * @property hasLoadFailed 最近一次讀取是否失敗；之前讀到的項目仍然保留
 */
internal data class LookupListContent(
    val items: List<LookupRowItem>,
    val hasLoaded: Boolean,
    val hasLoadFailed: Boolean,
)

/**
 * 一種主檔的清單：讀取失敗的說明、筆數、每個項目與補充說明
 *
 * @param kind 主檔的種類，決定標題與新增按鈕的名稱
 * @param content 目前讀到的內容
 * @param onAdd 使用者點了新增
 * @param onEdit 使用者要修改一個項目，參數是名稱
 * @param onDelete 使用者要刪除一個項目，參數是名稱
 * @param onBack 回到更多
 * @param modifier 外部傳入的 modifier
 * @param guide 清單下方的補充說明；沒有時為 `null`
 */
@Composable
internal fun LookupListScreen(
    kind: LookupListKind,
    content: LookupListContent,
    onAdd: () -> Unit,
    onEdit: (String) -> Unit,
    onDelete: (String) -> Unit,
    onBack: () -> Unit,
    modifier: Modifier = Modifier,
    guide: String? = null,
) {
    BLScreen(
        title = stringResource(kind.titleId),
        modifier = modifier,
        leading = BLScreenLeading.Back(onBack),
        actions = { BLIconButton(LKIcons.Plus, label = stringResource(kind.addLabelId), onClick = onAdd) },
    ) { padding ->
        if (content.hasLoaded || content.hasLoadFailed) {
            LookupList(kind, content, guide, contentPadding = padding, onEdit = onEdit, onDelete = onDelete)
        } else {
            BLCenteredContent(padding) { BLDelayedSpinner() }
        }
    }
}

/**
 * 讀到或讀取失敗之後的清單；沒有項目時空狀態置中，放不下時隨清單捲動
 *
 * @param kind 主檔的種類
 * @param content 目前讀到的內容
 * @param guide 清單下方的補充說明；沒有時為 `null`
 * @param contentPadding 避開標題列與系統列的距離
 * @param onEdit 使用者要修改一個項目，參數是名稱
 * @param onDelete 使用者要刪除一個項目，參數是名稱
 */
@Composable
private fun LookupList(
    kind: LookupListKind,
    content: LookupListContent,
    guide: String?,
    contentPadding: PaddingValues,
    onEdit: (String) -> Unit,
    onDelete: (String) -> Unit,
) {
    val items = content.items
    val rowKeys = remember(items) { occurrenceKeys(items.map { it.name }) }
    val editLabel = stringResource(kind.editLabelId)
    val isEmpty = content.hasLoaded && items.isEmpty()
    BoxWithConstraints(Modifier.fillMaxSize()) {
        val visibleHeight =
            maxHeight - contentPadding.calculateTopPadding() - contentPadding.calculateBottomPadding()
        LazyColumn(
            modifier = Modifier.fillMaxSize(),
            contentPadding = contentPadding,
            horizontalAlignment = Alignment.CenterHorizontally,
        ) {
            if (isEmpty) {
                item(key = "empty") {
                    EmptyLookupList(
                        kind = kind,
                        hasLoadFailed = content.hasLoadFailed,
                        guide = guide,
                        modifier = Modifier.heightIn(min = visibleHeight),
                    )
                }
            } else {
                if (content.hasLoadFailed) {
                    item(key = "failure") {
                        LoadFailureRow(columnModifier.padding(top = LKSpacing.spacing16))
                    }
                }
                if (content.hasLoaded) {
                    item(key = "count") { ItemCountHeader(items.size, columnModifier) }
                    itemsIndexed(items, key = { index, _ -> rowKeys[index] }) { index, item ->
                        Column(columnModifier.cardRow(index, items.lastIndex)) {
                            LookupRow(
                                item = item,
                                editLabel = editLabel,
                                onEdit = { onEdit(item.name) },
                                onDelete = { onDelete(item.name) },
                            )
                            if (index < items.lastIndex) BLRowDivider(startIndent = LKSpacing.spacing16)
                        }
                    }
                    if (guide != null) {
                        item(key = "guide") { LookupGuide(guide, columnModifier) }
                    }
                }
            }
        }
    }
}

/**
 * 讀到空的清單：由上而下是讀取失敗的說明、筆數、置中的空狀態與補充說明
 *
 * @param kind 主檔的種類
 * @param hasLoadFailed 最近一次讀取是否失敗
 * @param guide 清單下方的補充說明；沒有時為 `null`
 * @param modifier 指定整欄的最小高度
 */
@Composable
private fun EmptyLookupList(
    kind: LookupListKind,
    hasLoadFailed: Boolean,
    guide: String?,
    modifier: Modifier = Modifier,
) {
    Column(modifier.fillMaxWidth(), horizontalAlignment = Alignment.CenterHorizontally) {
        if (hasLoadFailed) LoadFailureRow(columnModifier.padding(top = LKSpacing.spacing16))
        ItemCountHeader(count = 0, columnModifier)
        Spacer(Modifier.weight(1f))
        LKEmptyState(
            title = stringResource(kind.emptyTitleId),
            modifier = columnModifier,
            message = stringResource(kind.emptyMessageId),
            icon = BLIcons.Tray,
        )
        Spacer(Modifier.weight(1f))
        if (guide != null) LookupGuide(guide, columnModifier)
    }
}

/**
 * 已建立的筆數
 *
 * @param count 筆數
 * @param modifier 套用在整列的 modifier
 */
@Composable
private fun ItemCountHeader(count: Int, modifier: Modifier) {
    BLSectionHeader(
        title = pluralStringResource(R.plurals.orders_lookup_label_items_created, count, formatCount(count)),
        modifier = modifier,
    )
}

/**
 * 清單下方的補充說明
 *
 * @param guide 說明的文字
 * @param modifier 套用在文字的 modifier
 */
@Composable
private fun LookupGuide(guide: String, modifier: Modifier) {
    Text(
        text = guide,
        modifier = modifier.padding(LKSpacing.spacing16),
        color = LKTheme.colors.textSecondary,
        style = LKTheme.typography.footnote,
    )
}

/**
 * 讀取失敗的說明；離開再回來時會重新讀取，所以沒有重試按鈕
 *
 * @param modifier 套用在整張卡片的 modifier
 */
@Composable
private fun LoadFailureRow(modifier: Modifier) {
    BLFormMessage(
        text = stringResource(R.string.orders_lookup_message_options_load_failed),
        modifier = modifier.cardRow(index = 0, lastIndex = 0),
    )
}

/**
 * 清單每一列的識別：同名的第幾個與名稱
 *
 * 舊資料可能有重複的名稱，只用名稱會讓清單無法建立；加上序號之後，移除其他項目時識別也不會改變
 *
 * @param names 依顯示順序的名稱
 * @return 和 [names] 順序相同而且不重複的識別
 */
internal fun occurrenceKeys(names: List<String>): List<String> {
    val counts = mutableMapOf<String, Int>()
    return names.map { name ->
        val occurrence = counts.getOrDefault(name, 0)
        counts[name] = occurrence + 1
        "$occurrence/$name"
    }
}

/** 有項目與補充說明的預覽，標準字級與兩倍字級 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun LookupListScreenPreview() {
    LookupListPreviewContent(
        kind = LookupListKind.PAYMENT_METHOD,
        content = LookupListContent(
            items = listOf(
                LookupRowItem("信用卡"),
                LookupRowItem("銀行轉帳", badges = listOf("銀行匯款")),
                LookupRowItem("無卡", badges = listOf("無卡")),
            ),
            hasLoaded = true,
            hasLoadFailed = true,
        ),
        guide = stringResource(R.string.orders_lookup_message_payment_method_guide),
    )
}

/** 沒有項目的預覽 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun LookupListScreenEmptyPreview() {
    LookupListPreviewContent(
        kind = LookupListKind.CATEGORY,
        content = LookupListContent(emptyList(), hasLoaded = true, hasLoadFailed = false),
    )
}

/** 第一次讀取失敗的預覽 */
@PreviewLightDark
@Composable
internal fun LookupListScreenFailedPreview() {
    LookupListPreviewContent(
        kind = LookupListKind.ORDER_SOURCE,
        content = LookupListContent(emptyList(), hasLoaded = false, hasLoadFailed = true),
    )
}

/**
 * 預覽共用的清單，沒有任何動作
 *
 * @param kind 主檔的種類
 * @param content 要顯示的內容
 * @param guide 清單下方的補充說明
 */
@Composable
private fun LookupListPreviewContent(
    kind: LookupListKind,
    content: LookupListContent,
    guide: String? = null,
) {
    LKTheme { LookupListScreen(kind, content, onAdd = {}, onEdit = {}, onDelete = {}, onBack = {}, guide = guide) }
}
