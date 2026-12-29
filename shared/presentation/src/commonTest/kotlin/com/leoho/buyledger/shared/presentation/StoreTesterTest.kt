package com.leoho.buyledger.shared.presentation

import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.withContext
import kotlin.test.Test
import kotlin.test.assertContains
import kotlin.test.assertFailsWith
import kotlin.test.assertFalse

/** 測試 [StoreTester]：說明完整的測試通過，有遺漏時失敗並指出是哪一項 */
class StoreTesterTest {

    /** 驗證每一項都有說明的測試通過，`receive` 與 `expectFault` 先執行目前時間的工作 */
    @Test
    fun testStore_每一項都有說明_通過() = testStore(
        makeReducer = { makeFormReducer() },
        runningEffects = setOf(TestKey.LOAD),
    ) {
        send("open")
        receive("loaded") { copy(name = "Amy") }
        send("save") { copy(revision = 1) }
        receive("saved")
        expectOutputs("closed")
        send("bad")
        expectFault(StoreFaultKind.REDUCER_FAILED)
    }

    // spectra-scenario: shared-presentation-store / An unstated state change
    /** 驗證 reducer 改了沒說明的欄位時失敗，訊息只列出值不同的欄位 */
    @Test
    fun send_沒有說明的狀態變化_失敗並列出欄位() {
        // Given
        val reducer = FormReducer { Next(copy(name = "Amy", revision = revision + 1)) }

        // When
        val failure = assertFailsWith<AssertionError> {
            testStore({ reducer }) { send("rename") { copy(name = "Amy") } }
        }

        // Then
        val message = failure.message.orEmpty()
        assertContains(message, "- revision：預期 0，實際 1")
        assertFalse(message.contains("- name"), message)
        assertFalse(message.contains("- note"), message)
    }

    /** 驗證狀態不是 data class 時，訊息印出兩份完整內容 */
    @Test
    fun send_狀態拆不出欄位_失敗訊息印出兩份內容() {
        // Given
        val reducer = TitleReducer()

        // When
        val failure = assertFailsWith<AssertionError> { testStore({ reducer }) { send("new") } }

        // Then
        val message = failure.message.orEmpty()
        assertContains(message, "預期：old")
        assertContains(message, "實際：new")
    }

    // spectra-scenario: shared-presentation-store / An unstated intent or output
    /** 驗證副作用回報的意圖沒有接收時失敗，訊息列出意圖 */
    @Test
    fun finish_沒有接收回報的意圖_失敗並列出意圖() {
        // When
        val failure = assertFailsWith<AssertionError> {
            testStore({ makeFormReducer() }, runningEffects = setOf(TestKey.LOAD)) { send("open") }
        }

        // Then
        assertContains(failure.message.orEmpty(), "- 意圖 loaded")
    }

    // spectra-scenario: shared-presentation-store / An unstated intent or output
    /** 驗證輸出沒有說明時失敗，訊息列出輸出 */
    @Test
    fun finish_沒有說明輸出_失敗並列出輸出() {
        // Given
        val reducer = FormReducer { Next(this, outputs = listOf("closed")) }

        // When
        val failure = assertFailsWith<AssertionError> { testStore({ reducer }) { send("close") } }

        // Then
        assertContains(failure.message.orEmpty(), "- 輸出 closed")
    }

    /** 驗證還有沒說明的輸出時，下一次 `send` 就失敗 */
    @Test
    fun send_前一步的輸出沒有說明_失敗() {
        // Given
        val reducer = FormReducer { Next(this, outputs = listOf("closed")) }

        // When
        val failure = assertFailsWith<AssertionError> {
            testStore({ reducer }) {
                send("first")
                send("second")
                expectOutputs("closed", "closed")
            }
        }

        // Then
        assertContains(failure.message.orEmpty(), "- 輸出 closed")
    }

    /** 驗證回報的錯誤沒有說明時失敗，訊息列出種類 */
    @Test
    fun finish_沒有說明錯誤_失敗並列出種類() {
        // Given
        val reducer = FormReducer { error("unexpected") }

        // When
        val failure = assertFailsWith<AssertionError> { testStore({ reducer }) { send("bad") } }

        // Then
        assertContains(failure.message.orEmpty(), "- 錯誤 REDUCER_FAILED")
    }

    /** 驗證回報的意圖和說明的不同時失敗，訊息列出兩者 */
    @Test
    fun receive_意圖和說明的不同_失敗並列出兩者() {
        // When
        val failure = assertFailsWith<AssertionError> {
            testStore({ makeFormReducer() }, runningEffects = setOf(TestKey.LOAD)) {
                send("open")
                receive("other")
            }
        }

        // Then
        assertContains(failure.message.orEmpty(), "預期 other，實際 loaded")
    }

    // spectra-scenario: shared-presentation-store / A subscription is still running
    /** 驗證持續訂閱的副作用沒有列在預期中時失敗，訊息列出鍵 */
    @Test
    fun finish_訂閱沒有列為執行中_失敗並列出鍵() {
        // When
        val failure = assertFailsWith<AssertionError> {
            testStore({ makeFormReducer() }) {
                send("open")
                receive("loaded") { copy(name = "Amy") }
            }
        }

        // Then
        assertContains(failure.message.orEmpty(), "多了 [LOAD]")
    }

    /** 驗證同一個鍵的副作用重複啟動時失敗，訊息列出多出來的那一份 */
    @Test
    fun finish_同一個鍵執行兩份_失敗並列出多出的鍵() {
        // Given
        val reducer = FormReducer {
            Next(this, effects = listOf(runEffect(TestKey.LOAD, cancelInFlight = false) { awaitCancellation() }))
        }

        // When
        val failure = assertFailsWith<AssertionError> {
            testStore({ reducer }, runningEffects = setOf(TestKey.LOAD)) {
                send("open")
                send("open")
            }
        }

        // Then
        assertContains(failure.message.orEmpty(), "多了 [LOAD]，少了 []")
    }

    /** 驗證列為執行中的副作用沒有在執行時失敗 */
    @Test
    fun finish_列為執行中的副作用沒有執行_失敗並列出鍵() {
        // When
        val failure = assertFailsWith<AssertionError> {
            testStore({ makeFormReducer() }, runningEffects = setOf(TestKey.LOAD)) {}
        }

        // Then
        assertContains(failure.message.orEmpty(), "少了 [LOAD]")
    }

    // spectra-scenario: shared-presentation-store / A write is still running
    /** 驗證寫入還沒結束時失敗，訊息列出鍵 */
    @Test
    fun finish_寫入沒有結束_失敗並列出鍵() {
        // Given
        val reducer = FormReducer { Next(this, effects = listOf(commitEffect { awaitCancellation() })) }

        // When
        val failure = assertFailsWith<AssertionError> { testStore({ reducer }) { send("save") } }

        // Then
        assertContains(failure.message.orEmpty(), "還有寫入沒有結束：[SAVE]")
    }

    /** 驗證副作用在關閉後沒有回應取消時失敗 */
    @Test
    fun finish_副作用不回應取消_失敗() {
        // Given
        val never = CompletableDeferred<Unit>()
        val reducer = FormReducer {
            val load = runEffect(TestKey.LOAD) { withContext(NonCancellable) { never.await() } }
            Next(this, effects = listOf(load))
        }

        // When
        val failure = assertFailsWith<AssertionError> {
            testStore({ reducer }, runningEffects = setOf(TestKey.LOAD)) { send("open") }
        }

        // Then
        assertContains(failure.message.orEmpty(), "關閉後還有副作用沒有結束")
    }

    /**
     * 建立涵蓋副作用、寫入、輸出與錯誤的表單 reducer
     *
     * @return 依意圖決定結果的 reducer
     */
    private fun makeFormReducer(): FormReducer = FormReducer { intent ->
        when (intent) {
            "open" -> Next(
                this,
                effects = listOf(
                    runEffect(TestKey.LOAD) {
                        emit("loaded")
                        awaitCancellation()
                    },
                ),
            )

            "loaded" -> Next(copy(name = "Amy"))

            "save" -> Next(
                copy(revision = revision + 1),
                effects = listOf(commitEffect { CommitResult.Completed("saved") }),
            )

            "saved" -> Next(this, outputs = listOf("closed"))

            "bad" -> error("unexpected")

            else -> Next(this)
        }
    }

    /**
     * 有多個欄位的狀態
     *
     * @property name 名稱
     * @property revision 修改次數
     * @property note 沒有意圖會改的欄位
     */
    private data class FormState(
        val name: String = "",
        val revision: Int = 0,
        val note: String = "",
    )

    /**
     * 由傳入的函式決定結果的 reducer
     *
     * @property reducing 由目前的狀態與意圖算出結果
     */
    private class FormReducer(private val reducing: FormState.(String) -> Next<FormState, String, String>) :
        Reducer<FormState, String, String> {

        /**
         * 空白的表單
         *
         * @return 初始狀態
         */
        override fun initialState(): FormState = FormState()

        /**
         * 呼叫傳入的函式
         *
         * @param state 目前的狀態
         * @param intent 要處理的意圖
         * @return 函式的結果
         */
        override fun reduce(state: FormState, intent: String): Next<FormState, String, String> = state.reducing(intent)
    }

    /** 狀態是字串、以意圖取代狀態的 reducer */
    private class TitleReducer : Reducer<String, String, String> {

        /**
         * 固定的標題
         *
         * @return `old`
         */
        override fun initialState(): String = "old"

        /**
         * 以意圖作為新的標題
         *
         * @param state 目前的標題
         * @param intent 新的標題
         * @return 新的標題
         */
        override fun reduce(state: String, intent: String): Next<String, String, String> = Next(intent)
    }
}
