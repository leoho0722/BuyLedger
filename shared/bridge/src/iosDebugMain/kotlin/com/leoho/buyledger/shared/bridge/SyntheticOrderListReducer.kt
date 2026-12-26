package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.coremodel.trimmedWhitespace
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.Next
import com.leoho.buyledger.shared.presentation.Reducer

/** 合成訂單清單副作用的鍵 */
internal enum class SyntheticOrderListEffectKey : EffectKey {

    /** 建立列；資料再次改變時取消上一次 */
    BUILD_ROWS,
}

/**
 * 合成訂單清單的邏輯
 *
 * 列只在資料改變時由副作用建立，處理搜尋時只篩選與分組既有的列；使用者輸入的文字原樣保存
 *
 * @property rowCount 要建立的筆數
 */
internal class SyntheticOrderListReducer(
    private val rowCount: Int,
) : Reducer<SyntheticOrderListState, SyntheticOrderListIntent, SyntheticOrderListOutput> {

    /**
     * 還沒有建立列的狀態
     *
     * @return 已有自由文字與金額、清單是空的狀態
     */
    override fun initialState(): SyntheticOrderListState = SyntheticOrderListState(
        searchText = "",
        generation = 0,
        note = "已付訂金",
        amount = "300",
        sections = emptyList(),
        rows = emptyList(),
    )

    /**
     * 處理一個意圖
     *
     * @param state 目前的狀態
     * @param intent 要處理的意圖
     * @return 新的狀態、要啟動的副作用與要送出的輸出
     */
    override fun reduce(
        state: SyntheticOrderListState,
        intent: SyntheticOrderListIntent,
    ): Next<SyntheticOrderListState, SyntheticOrderListIntent, SyntheticOrderListOutput> = when (intent) {
        is SyntheticOrderListIntent.SearchTextChanged -> Next(
            state.copy(
                searchText = intent.text,
                sections = groupSyntheticOrderRows(state.rows, intent.text),
            ),
        )
        is SyntheticOrderListIntent.NoteChanged -> Next(state.copy(note = intent.text))
        is SyntheticOrderListIntent.AmountChanged -> Next(state.copy(amount = intent.amount))
        SyntheticOrderListIntent.SaveRequested ->
            Next(state, outputs = listOf(SyntheticOrderListOutput.Saved(state.note.trimmedWhitespace())))
        SyntheticOrderListIntent.RebuildRequested ->
            Next(state, effects = listOf(buildRows { buildSyntheticOrderRows(rowCount) }))
        is SyntheticOrderListIntent.RowTotalReplaced -> Next(
            state,
            effects = listOf(
                buildRows { state.rows.map { if (it.id == intent.id) it.copy(total = intent.total) else it } },
            ),
        )
        is SyntheticRowsBuilt -> Next(
            state.copy(
                generation = state.generation + 1,
                sections = groupSyntheticOrderRows(intent.rows, state.searchText),
                rows = intent.rows,
            ),
        )
    }

    /**
     * 在計算用的派送器建立列；完成之前畫面保留原本的列
     *
     * @param build 建立全部的列
     * @return 建立列的副作用
     */
    private fun buildRows(build: () -> List<SyntheticOrderRow>): Effect<SyntheticOrderListIntent> =
        Effect.Run<SyntheticOrderListIntent>(
            key = SyntheticOrderListEffectKey.BUILD_ROWS,
            cancelInFlight = true,
            failureIntent = null,
        ) {
            val rows = compute { build() }
            emit(SyntheticRowsBuilt(rows))
        }
}
