package com.leoho.buyledger.ui.orders.merge

import androidx.compose.foundation.clickable
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.PaddingValues
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.widthIn
import androidx.compose.foundation.lazy.LazyColumn
import androidx.compose.foundation.lazy.LazyListScope
import androidx.compose.foundation.lazy.LazyListState
import androidx.compose.foundation.lazy.itemsIndexed
import androidx.compose.foundation.lazy.rememberLazyListState
import androidx.compose.material3.Text
import androidx.compose.runtime.Composable
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.graphics.ImageBitmap
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.res.stringResource
import androidx.compose.ui.semantics.Role
import androidx.compose.ui.tooling.preview.Preview
import androidx.compose.ui.tooling.preview.PreviewLightDark
import com.leoho.buyledger.R
import com.leoho.buyledger.platform.OrderPhotoReference
import com.leoho.buyledger.shared.presentation.ordermerge.OrderMergeCandidate
import com.leoho.buyledger.shared.presentation.ordermerge.OrderMergeContent
import com.leoho.buyledger.shared.presentation.ordermerge.OrderMergeDayKind
import com.leoho.buyledger.shared.presentation.ordermerge.OrderMergeFilterNotice
import com.leoho.buyledger.shared.presentation.ordermerge.OrderMergeIntent
import com.leoho.buyledger.shared.presentation.ordermerge.OrderMergeNotice
import com.leoho.buyledger.shared.presentation.ordermerge.OrderMergeSection
import com.leoho.buyledger.shared.presentation.ordermerge.OrderMergeState
import com.leoho.buyledger.shared.presentation.ordermerge.OrderMergeStep
import com.leoho.buyledger.ui.components.BLOrderRow
import com.leoho.buyledger.ui.components.BLTestTags
import com.leoho.buyledger.ui.components.OrderRowTrailing
import com.leoho.buyledger.ui.components.orderRowDividerInset
import com.leoho.buyledger.ui.designsystem.BLCenteredContent
import com.leoho.buyledger.ui.designsystem.BLLoadFailure
import com.leoho.buyledger.ui.designsystem.BLNoticeDialog
import com.leoho.buyledger.ui.designsystem.BLRowDivider
import com.leoho.buyledger.ui.designsystem.BLScreen
import com.leoho.buyledger.ui.designsystem.BLScreenLeading
import com.leoho.buyledger.ui.designsystem.BLSearchField
import com.leoho.buyledger.ui.designsystem.BLSectionHeader
import com.leoho.buyledger.ui.designsystem.cardRow
import com.leoho.buyledger.ui.format.DateStyle
import com.leoho.buyledger.ui.format.currentLocale
import com.leoho.buyledger.ui.format.formatDate
import io.github.leoho0722.leokit.LKTheme
import io.github.leoho0722.leokit.components.LKEmptyState
import io.github.leoho0722.leokit.components.LKSpinner
import io.github.leoho0722.leokit.tokens.LKSize
import io.github.leoho0722.leokit.tokens.LKSpacing
import java.time.ZoneId
import java.time.ZoneOffset

/**
 * 合併訂單：先選另一筆訂單，照片超過上限時再選要保留的照片
 *
 * @param state 要顯示的狀態
 * @param timeZone 顯示訂單日期的時區
 * @param loadPhoto 依最長邊的像素讀取照片，讀不到時回傳 `null`
 * @param onIntent 送出畫面的意圖
 * @param modifier 外部傳入的 modifier
 */
@Composable
fun OrderMergeScreen(
    state: OrderMergeState,
    timeZone: ZoneId,
    loadPhoto: suspend (OrderPhotoReference, Int) -> ImageBitmap?,
    onIntent: (OrderMergeIntent) -> Unit,
    modifier: Modifier = Modifier,
) {
    // 從照片返回時清單停在原本的位置
    val listState = rememberLazyListState()
    when (val step = state.step) {
        OrderMergeStep.SelectCandidate -> CandidatePicker(state, timeZone, listState, onIntent, modifier)
        is OrderMergeStep.SelectPhotos -> OrderMergePhotoPicker(step, loadPhoto, onIntent, modifier)
    }
    state.notice?.let { notice ->
        BLNoticeDialog(
            title = stringResource(R.string.orders_list_label_operation_failed),
            message = stringResource(
                when (notice) {
                    OrderMergeNotice.LOAD_FAILED -> R.string.orders_general_message_orders_loaded_try
                    OrderMergeNotice.SOURCES_CHANGED -> R.string.orders_merge_message_orders_changed_elsewhere
                },
            ),
            onDismiss = { onIntent(OrderMergeIntent.NoticeDismissed) },
        )
    }
}

/**
 * 可以合併的訂單，可以搜尋
 *
 * @param state 要顯示的狀態
 * @param timeZone 顯示訂單日期的時區
 * @param listState 清單的捲動位置
 * @param onIntent 送出畫面的意圖
 * @param modifier 套用在整個畫面的 modifier
 */
@Composable
private fun CandidatePicker(
    state: OrderMergeState,
    timeZone: ZoneId,
    listState: LazyListState,
    onIntent: (OrderMergeIntent) -> Unit,
    modifier: Modifier = Modifier,
) {
    BLScreen(
        title = stringResource(R.string.orders_detail_label_merge_orders),
        modifier = modifier,
        leading = BLScreenLeading.Close(stringResource(R.string.common_action_cancel)) {
            onIntent(OrderMergeIntent.CancelTapped)
        },
    ) { padding ->
        when (val content = state.content) {
            OrderMergeContent.Loading -> BLCenteredContent(padding) {
                LKSpinner(contentDescription = stringResource(R.string.common_action_label_loading))
            }

            OrderMergeContent.Failed -> BLCenteredContent(padding) {
                BLLoadFailure(
                    title = stringResource(R.string.common_ui_label_unable_load),
                    message = stringResource(R.string.orders_general_message_orders_loaded_try),
                    onRetry = { onIntent(OrderMergeIntent.RetryRequested) },
                )
            }

            is OrderMergeContent.Loaded -> Column(
                modifier = Modifier.fillMaxSize().padding(top = padding.calculateTopPadding()),
                horizontalAlignment = Alignment.CenterHorizontally,
            ) {
                BLSearchField(
                    query = state.searchText,
                    onQueryChange = { onIntent(OrderMergeIntent.SearchTextChanged(it)) },
                    placeholder = stringResource(R.string.common_action_action_search),
                    modifier = columnModifier,
                )
                val bottomPadding = PaddingValues(bottom = padding.calculateBottomPadding())
                if (content.sections.isEmpty()) {
                    BLCenteredContent(bottomPadding) {
                        LKEmptyState(
                            title = stringResource(R.string.orders_merge_label_orders_available_merge),
                            message = stringResource(R.string.orders_merge_message_orders_only_merged),
                        )
                    }
                } else {
                    CandidateList(content.sections, timeZone, listState, bottomPadding) {
                        onIntent(OrderMergeIntent.CandidateTapped(it))
                    }
                }
            }
        }
    }
}

/** 內容的寬度與左右的邊距 */
private val columnModifier: Modifier = Modifier
    .widthIn(max = LKSize.contentMax)
    .fillMaxWidth()
    .padding(horizontal = LKSpacing.spacing16)

/**
 * 依日期分段的訂單
 *
 * @param sections 每一天的訂單，至少一段
 * @param timeZone 顯示日期的時區
 * @param listState 清單的捲動位置
 * @param contentPadding 避開系統列的距離
 * @param onSelect 使用者選了一筆訂單，參數是訂單編號
 */
@Composable
private fun CandidateList(
    sections: List<OrderMergeSection>,
    timeZone: ZoneId,
    listState: LazyListState,
    contentPadding: PaddingValues,
    onSelect: (String) -> Unit,
) {
    LazyColumn(
        modifier = Modifier.fillMaxSize(),
        state = listState,
        contentPadding = contentPadding,
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        for (section in sections) candidateSection(section, timeZone, onSelect)
    }
}

/**
 * 同一天的訂單；最後一段另外說明清單的條件
 *
 * @receiver 清單的內容
 * @param section 要顯示的一段
 * @param timeZone 顯示日期的時區
 * @param onSelect 使用者選了一筆訂單，參數是訂單編號
 */
private fun LazyListScope.candidateSection(
    section: OrderMergeSection,
    timeZone: ZoneId,
    onSelect: (String) -> Unit,
) {
    item(key = "day/${section.dayStartEpochMillis}", contentType = "day") {
        BLSectionHeader(dayTitle(section, timeZone), columnModifier)
    }
    val candidates = section.candidates
    itemsIndexed(candidates, key = { _, order -> order.id }, contentType = { _, _ -> "order" }) { index, order ->
        Column(columnModifier.cardRow(index, candidates.lastIndex)) {
            BLOrderRow(
                customerName = order.customerName,
                orderedAtEpochMillis = order.dateEpochMillis,
                itemSummary = order.itemSummary,
                categories = order.categories,
                trailing = OrderRowTrailing.ChargedAmount(order.chargedAmount),
                timeZone = timeZone,
                modifier = Modifier
                    .testTag(BLTestTags.order(order.id))
                    .clickable(role = Role.Button) { onSelect(order.id) },
                isShowingDate = false,
            )
            if (index < candidates.lastIndex) BLRowDivider(startIndent = orderRowDividerInset)
        }
    }
    val notice = section.filterNotice ?: return
    item(key = "notice", contentType = "notice") {
        Text(
            text = stringResource(
                R.string.orders_merge_message_candidate_filter_notice,
                notice.currencyCode,
                notice.customerName,
            ),
            modifier = columnModifier.padding(vertical = LKSpacing.spacing12),
            color = LKTheme.colors.textSecondary,
            style = LKTheme.typography.footnote,
        )
    }
}

/**
 * 一段訂單的日期標題；今天與昨天由 Store 判斷
 *
 * @param section 要顯示的一段
 * @param timeZone 顯示日期的時區
 * @return 例如「今天」或「12月24日週四」
 */
@Composable
private fun dayTitle(section: OrderMergeSection, timeZone: ZoneId): String = when (section.dayKind) {
    OrderMergeDayKind.TODAY -> stringResource(R.string.common_date_today)

    OrderMergeDayKind.YESTERDAY -> stringResource(R.string.common_date_yesterday)

    OrderMergeDayKind.SAME_YEAR ->
        formatDate(section.dayStartEpochMillis, DateStyle.DAY_TITLE, timeZone, currentLocale)

    OrderMergeDayKind.OTHER_YEAR ->
        formatDate(section.dayStartEpochMillis, DateStyle.DAY_TITLE_WITH_YEAR, timeZone, currentLocale)
}

/**
 * 預覽使用的候選清單
 *
 * @param sections 每一天的訂單
 * @return 還沒選擇訂單的狀態
 */
private fun sampleState(sections: List<OrderMergeSection>): OrderMergeState = OrderMergeState(
    content = OrderMergeContent.Loaded(sections),
    searchText = "",
    step = OrderMergeStep.SelectCandidate,
    loadingCandidateId = null,
    notice = null,
    isFinished = false,
)

/** 一筆可以合併的訂單 */
private val sampleSection = OrderMergeSection(
    dayKind = OrderMergeDayKind.TODAY,
    dayStartEpochMillis = 0,
    candidates = listOf(
        OrderMergeCandidate(
            id = "BL-2612-024",
            customerName = "林書宇",
            itemSummary = "眼藥水 ×2",
            categories = listOf("藥妝"),
            chargedAmount = "3200",
            dateEpochMillis = 0,
        ),
    ),
    filterNotice = OrderMergeFilterNotice(currencyCode = "JPY", customerName = "林書宇"),
)

/** 一筆候選的預覽 */
@PreviewLightDark
@Preview(fontScale = 2f)
@Composable
internal fun OrderMergeScreenPreview() {
    LKTheme {
        OrderMergeScreen(
            state = sampleState(listOf(sampleSection)),
            timeZone = ZoneOffset.UTC,
            loadPhoto = { _, _ -> null },
            onIntent = {},
        )
    }
}

/** 沒有候選的預覽 */
@PreviewLightDark
@Composable
internal fun OrderMergeScreenEmptyPreview() {
    LKTheme {
        OrderMergeScreen(sampleState(emptyList()), ZoneOffset.UTC, loadPhoto = { _, _ -> null }, onIntent = {})
    }
}
