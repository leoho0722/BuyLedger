package com.leoho.buyledger.ui.navigation

import com.leoho.buyledger.shared.presentation.CommitResult
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.Next
import com.leoho.buyledger.shared.presentation.Reducer
import kotlinx.coroutines.awaitCancellation

/**
 * 測試畫面的狀態
 *
 * @property tapCount 點擊的次數
 * @property text 輸入的文字
 */
data class TestScreenState(val tapCount: Int = 0, val text: String = "")

/** 測試畫面的意圖 */
sealed interface TestScreenIntent {

    /** Store 建立之後送出一次，開始觀察它什麼時候關閉 */
    data object Opened : TestScreenIntent

    /** 使用者點擊按鈕 */
    data object Tapped : TestScreenIntent

    /**
     * 使用者修改文字
     *
     * @property text 修改後的整段文字
     */
    data class TextChanged(val text: String) : TestScreenIntent

    /**
     * 送出一個輸出
     *
     * @property value 輸出的內容
     */
    data class OutputRequested(val value: String) : TestScreenIntent

    /**
     * 開始一次寫入
     *
     * @property write 寫入的工作，回傳是否成功
     */
    class WriteRequested(val write: suspend () -> Boolean) : TestScreenIntent

    /** 寫入結束，不論成功或失敗 */
    data object WriteFinished : TestScreenIntent
}

/**
 * 測試畫面的輸出
 *
 * @property screenIndex 送出的畫面是第幾個建立的
 * @property value 輸出的內容
 */
data class TestScreenOutput(val screenIndex: Int, val value: String)

/**
 * 測試畫面的邏輯，寫入與輸出都由測試決定
 *
 * @property screenIndex 這個畫面是第幾個建立的，寫進每個輸出
 * @property onClosed Store 關閉時在主執行緒呼叫；沒有送出 [TestScreenIntent.Opened] 時不呼叫
 */
class TestScreenReducer(
    private val screenIndex: Int,
    private val onClosed: () -> Unit,
) : Reducer<TestScreenState, TestScreenIntent, TestScreenOutput> {

    /**
     * 還沒有操作過
     *
     * @return 沒有文字的狀態
     */
    override fun initialState(): TestScreenState = TestScreenState()

    /**
     * 處理一個意圖
     *
     * @param state 目前的狀態
     * @param intent 要處理的意圖
     * @return 新的狀態、副作用與輸出
     */
    override fun reduce(
        state: TestScreenState,
        intent: TestScreenIntent,
    ): Next<TestScreenState, TestScreenIntent, TestScreenOutput> = when (intent) {
        TestScreenIntent.Opened -> Next(state, effects = listOf(observeClosing()))
        TestScreenIntent.Tapped -> Next(state.copy(tapCount = state.tapCount + 1))
        is TestScreenIntent.TextChanged -> Next(state.copy(text = intent.text))
        is TestScreenIntent.OutputRequested ->
            Next(state, outputs = listOf(TestScreenOutput(screenIndex, intent.value)))
        is TestScreenIntent.WriteRequested -> Next(state, effects = listOf(write(intent.write)))
        TestScreenIntent.WriteFinished -> Next(state)
    }

    /**
     * 等到 Store 關閉
     *
     * @return 不會自己結束的副作用
     */
    private fun observeClosing(): Effect<TestScreenIntent> = Effect.Run<TestScreenIntent>(
        key = TestScreenEffectKey.OBSERVE_CLOSING,
        cancelInFlight = true,
        failureIntent = null,
    ) {
        try {
            awaitCancellation()
        } finally {
            onClosed()
        }
    }

    /**
     * 執行測試決定的寫入；離開畫面後才失敗時要告知使用者
     *
     * @param work 寫入的工作，回傳是否成功
     * @return 寫入的副作用
     */
    private fun write(work: suspend () -> Boolean): Effect<TestScreenIntent> = Effect.Commit<TestScreenIntent>(
        key = TestScreenEffectKey.WRITE,
        failureIntent = TestScreenIntent.WriteFinished,
    ) {
        if (work()) {
            CommitResult.Completed(TestScreenIntent.WriteFinished)
        } else {
            CommitResult.Failed(TestScreenIntent.WriteFinished, code = "TEST_WRITE_FAILED")
        }
    }

    /** 測試畫面的副作用 */
    private enum class TestScreenEffectKey : EffectKey {

        /** 觀察 Store 什麼時候關閉 */
        OBSERVE_CLOSING,

        /** 寫入 */
        WRITE,
    }
}
