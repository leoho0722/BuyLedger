@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation

import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.test.TestResult
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runTest
import kotlin.test.fail

/**
 * 以窮舉的方式測試 [Store]：每個意圖造成的狀態變化、副作用回報的意圖、輸出與錯誤都要說明
 *
 * 依序用 [send]、[receive]、[expectOutputs] 與 [expectFault] 說明，最後由 [finish] 確認沒有遺漏
 *
 * @param S 狀態的型別
 * @param I 意圖的型別
 * @param O 輸出的型別
 * @param reducer 要測試的 reducer
 * @property testScope 執行測試的 scope，兩個派送器都使用它的虛擬時間
 */
internal class StoreTester<S : Any, I : Any, O : Any>(reducer: Reducer<S, I, O>, val testScope: TestScope) {

    /** 記下處理過的意圖、狀態與輸出 */
    private val recorder = RecordingReducer(reducer)

    /** 記下回報的錯誤 */
    private val reporter = RecordingFaultReporter()

    /** 實際執行的 Store */
    private val store = Store(recorder, testScope.makeTestRuntime(reporter))

    /** 已經說明到的狀態 */
    private var expectedState = store.state.value

    /**
     * 送出意圖並說明狀態變化
     *
     * @param intent 要送出的意圖
     * @param change 由目前的狀態算出預期的狀態；不傳代表狀態不變
     * @throws AssertionError 之前還有沒說明的內容，或狀態和說明的不同時
     */
    fun send(intent: I, change: S.() -> S = { this }) {
        requireNothingUnstated()
        store.send(intent)
        expectStep(intent, change)
    }

    /**
     * 說明副作用回報的下一個意圖；還沒有意圖時先執行目前時間的工作
     *
     * @param intent 預期回報的意圖
     * @param change 由目前的狀態算出預期的狀態；不傳代表狀態不變
     * @throws AssertionError 沒有回報，或意圖、狀態和說明的不同時
     */
    fun receive(intent: I, change: S.() -> S = { this }) {
        if (recorder.steps.isEmpty()) testScope.testScheduler.runCurrent()
        expectStep(intent, change)
    }

    /**
     * 說明到目前為止還沒說明的全部輸出
     *
     * @param expected 依送出順序排列的輸出
     * @throws AssertionError 輸出和說明的不同時
     */
    fun expectOutputs(vararg expected: O) {
        if (recorder.outputs != expected.toList()) {
            fail("輸出和說明的不同：預期 ${expected.toList()}，實際 ${recorder.outputs}")
        }
        recorder.outputs.clear()
    }

    /**
     * 說明下一個回報的錯誤；還沒有錯誤時先執行目前時間的工作
     *
     * @param kind 預期的種類
     * @param detail 預期的內容；不傳代表不比對
     * @throws AssertionError 沒有錯誤，或種類、內容不同時
     */
    fun expectFault(kind: StoreFaultKind, detail: String? = null) {
        if (reporter.faults.isEmpty()) testScope.testScheduler.runCurrent()
        val fault = reporter.faults.removeFirstOrNull() ?: fail("沒有回報錯誤 $kind")
        if (fault.kind != kind) fail("錯誤的種類不同：預期 $kind，實際 ${fault.kind} (${fault.detail})")
        if (detail != null && fault.detail != detail) fail("錯誤的內容不同：預期 $detail，實際 ${fault.detail}")
    }

    /**
     * 執行目前時間的工作，確認沒有遺漏後關閉 [Store]
     *
     * @param runningEffects 預期還在執行的 [Effect.Run] 的鍵，例如持續訂閱資料；每個鍵剛好執行一份
     * @throws AssertionError 還有沒說明的內容、沒結束的寫入、執行中的副作用和預期不同，或關閉後副作用沒有結束時
     */
    fun finish(runningEffects: Set<EffectKey>) {
        testScope.testScheduler.runCurrent()
        requireNothingUnstated()
        val commits = store.runningCommitKeys
        if (commits.isNotEmpty()) fail("還有寫入沒有結束：$commits")
        val running = store.runningEffectKeys
        val unexpected = running.toMutableList().apply { runningEffects.forEach(::remove) }
        val missing = runningEffects - running.toSet()
        if (unexpected.isNotEmpty() || missing.isNotEmpty()) {
            fail("執行中的副作用和說明的不同：多了 $unexpected，少了 $missing")
        }
        store.close()
        testScope.testScheduler.runCurrent()
        if (store.hasUnfinishedEffects) fail("關閉後還有副作用沒有結束：$running")
        requireNothingUnstated()
    }

    /**
     * 取出下一個處理過的意圖並比對
     *
     * @param intent 預期的意圖
     * @param change 由目前的狀態算出預期的狀態
     * @throws AssertionError 沒有處理任何意圖，或意圖、狀態不同時
     */
    private fun expectStep(intent: I, change: S.() -> S) {
        val step = recorder.steps.removeFirstOrNull() ?: fail("沒有收到意圖 $intent")
        if (step.intent != intent) fail("收到的意圖和說明的不同：預期 $intent，實際 ${step.intent}")
        val expected = expectedState.change()
        if (step.state != expected) fail("$intent 之後的狀態和說明的不同：${describeDifference(expected, step.state)}")
        expectedState = step.state
    }

    /**
     * 確認沒有還沒說明的意圖、輸出與錯誤
     *
     * @throws AssertionError 還有沒說明的內容時，訊息逐項列出
     */
    private fun requireNothingUnstated() {
        val unstated = recorder.steps.map { "意圖 ${it.intent}" } +
            recorder.outputs.map { "輸出 $it" } +
            reporter.faults.map { "錯誤 ${it.kind}：${it.detail}" }
        if (unstated.isNotEmpty()) fail(unstated.joinToString("\n", prefix = "還有沒說明的內容：\n") { "- $it" })
    }

    /**
     * 一個處理過的意圖
     *
     * @param S 狀態的型別
     * @param I 意圖的型別
     * @property intent 處理的意圖
     * @property state 處理後的狀態
     */
    private class Step<S, I>(val intent: I, var state: S)

    /**
     * 包在受測 reducer 外面，記下每次處理
     *
     * @param S 狀態的型別
     * @param I 意圖的型別
     * @param O 輸出的型別
     * @property base 受測的 reducer
     */
    private class RecordingReducer<S : Any, I : Any, O : Any>(private val base: Reducer<S, I, O>) : Reducer<S, I, O> {

        /** 還沒說明的意圖 */
        val steps = ArrayDeque<Step<S, I>>()

        /** 還沒說明的輸出 */
        val outputs = mutableListOf<O>()

        /**
         * 受測 reducer 的初始狀態
         *
         * @return 初始狀態
         */
        override fun initialState(): S = base.initialState()

        /**
         * 交給受測的 reducer 處理；它丟出例外時，記成狀態不變
         *
         * @param state 目前的狀態
         * @param intent 要處理的意圖
         * @return 受測 reducer 的結果
         */
        override fun reduce(state: S, intent: I): Next<S, I, O> {
            val step = Step(intent, state)
            steps.add(step)
            val next = base.reduce(state, intent)
            step.state = next.state
            outputs.addAll(next.outputs)
            return next
        }
    }
}

/**
 * 以 [StoreTester] 執行一個測試，結束時自動確認沒有遺漏
 *
 * @param S 狀態的型別
 * @param I 意圖的型別
 * @param O 輸出的型別
 * @param makeReducer 建立受測的 reducer，可以使用測試的 scope
 * @param runningEffects 測試結束時預期還在執行的 [Effect.Run] 的鍵，每個鍵剛好執行一份
 * @param body 送出意圖並說明結果
 * @return 測試的結果
 * @throws AssertionError 有任何內容沒有說明或和說明的不同時
 */
internal fun <S : Any, I : Any, O : Any> testStore(
    makeReducer: TestScope.() -> Reducer<S, I, O>,
    runningEffects: Set<EffectKey> = emptySet(),
    body: suspend StoreTester<S, I, O>.() -> Unit,
): TestResult = runTest {
    val tester = StoreTester(makeReducer(), this)
    tester.body()
    tester.finish(runningEffects)
}

/**
 * 說明兩個狀態的差異
 *
 * Kotlin/Native 沒有屬性反射，所以從 data class 的 `toString()` 拆出最外層的欄位
 *
 * @param expected 說明的狀態
 * @param actual 實際的狀態
 * @return 值不同的欄位各一行；拆不出來時是兩份完整內容
 */
private fun describeDifference(expected: Any, actual: Any): String {
    val changes = outermostFields(expected.toString())?.let { before ->
        outermostFields(actual.toString())?.let { after ->
            (before.keys + after.keys)
                .filter { before[it] != after[it] }
                .map { "- $it：預期 ${before[it]}，實際 ${after[it]}" }
        }
    }
    if (changes.isNullOrEmpty()) return "\n預期：$expected\n實際：$actual"
    return changes.joinToString("\n", prefix = "\n")
}

/**
 * 把 `名稱(欄位=值, …)` 拆成欄位，值裡括號內的逗號不分開
 *
 * @param text data class 的 `toString()`
 * @return 依宣告順序排列的欄位與值；不是這個格式時是 `null`
 */
private fun outermostFields(text: String): Map<String, String>? {
    val open = text.indexOf('(')
    if (open <= 0 || !text.endsWith(')')) return null
    val body = text.substring(open + 1, text.lastIndex)
    val fields = mutableMapOf<String, String>()
    var depth = 0
    var start = 0
    for (index in 0..body.length) {
        when (val character = body.getOrNull(index)) {
            '(', '[', '{' -> depth++

            ')', ']', '}' -> depth--

            null, ',' -> if (character == null || depth == 0) {
                val field = body.substring(start, index).trim()
                val name = field.substringBefore('=', missingDelimiterValue = "")
                if (name.isEmpty() || !name.all { it.isLetterOrDigit() || it == '_' }) return null
                fields[name] = field.substringAfter('=')
                start = index + 1
            }
        }
    }
    return fields.takeIf { depth == 0 }
}
