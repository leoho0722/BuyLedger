@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.platform.biometrics

import androidx.lifecycle.ViewModelProvider
import androidx.lifecycle.ViewModelStore
import androidx.lifecycle.viewmodel.initializer
import androidx.lifecycle.viewmodel.viewModelFactory
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.Job
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.cancelAndJoin
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.TestScope
import kotlinx.coroutines.test.runCurrent
import kotlinx.coroutines.test.runTest
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertTrue

/** 測試前後兩次驗證的順序：上一次的系統驗證結束之前，下一次不開始 */
class PromptTurnsTest {

    /** 要測試的規則 */
    private val turns = PromptTurns()

    /** 已經開始的每一次驗證，依開始的順序 */
    private val startedTurns = mutableListOf<PromptTurn>()

    /** 驗證取消時立刻返回，但要等系統的驗證結束，下一次才開始 */
    @Test
    fun withTurn_前一次取消而系統還沒結束_結束後才開始下一次() = runTest {
        // Given
        val first = launchPrompt()
        runCurrent()

        // When
        first.cancelAndJoin()
        val second = launchPrompt()
        runCurrent()
        val startedBeforeEnd = startedTurns.size
        startedTurns.first().promptEnded()
        runCurrent()

        // Then
        assertEquals(1, startedBeforeEnd, "系統的驗證還沒結束就開始下一次")
        assertEquals(2, startedTurns.size)
        second.cancel()
    }

    /** 驗證系統的驗證先結束時，呼叫端返回後就輪到下一次 */
    @Test
    fun withTurn_前一次有結果_下一次立刻開始() = runTest {
        // Given
        turns.withTurn { turn ->
            turn.promptStarted()
            turn.promptEnded()
        }

        // When
        val second = launchPrompt()
        runCurrent()

        // Then
        assertEquals(1, startedTurns.size)
        second.cancel()
    }

    /** 驗證沒有顯示系統的驗證畫面就返回時，下一次不用等待 */
    @Test
    fun withTurn_前一次沒有顯示驗證畫面_下一次立刻開始() = runTest {
        // Given
        turns.withTurn { }

        // When
        val second = launchPrompt()
        runCurrent()

        // Then
        assertEquals(1, startedTurns.size)
        second.cancel()
    }

    /** 驗證還在等待時取消的那一次不會開始，再下一次照常輪到 */
    @Test
    fun withTurn_等待期間取消_不開始而且再下一次照常開始() = runTest {
        // Given
        val first = launchPrompt()
        runCurrent()
        val waiting = launchPrompt()
        runCurrent()

        // When
        waiting.cancelAndJoin()
        val third = launchPrompt()
        first.cancelAndJoin()
        startedTurns.first().promptEnded()
        runCurrent()

        // Then
        assertEquals(2, startedTurns.size)
        assertTrue(waiting.isCancelled)
        third.cancel()
    }

    /** 驗證已經輪到下一次之後，前一次重複告知結束不會讓再下一次提早開始 */
    @Test
    fun promptEnded_已經輪到下一次_再下一次仍在等待() = runTest {
        // Given
        val first = launchPrompt()
        runCurrent()
        first.cancelAndJoin()
        startedTurns.first().promptEnded()
        val second = launchPrompt()
        runCurrent()
        val third = launchPrompt()

        // When
        startedTurns.first().promptEnded()
        runCurrent()

        // Then
        assertEquals(2, startedTurns.size)
        second.cancel()
        third.cancel()
    }

    /** 驗證 Activity 結束、系統不再回報結果時，下一次仍會開始 */
    @Test
    fun onCleared_系統沒有回報結果_下一次開始() = runTest {
        // Given
        val store = ViewModelStore()
        val factory = viewModelFactory { initializer { PromptLifetime() } }
        val first = launchPrompt()
        runCurrent()
        ViewModelProvider.create(store, factory)[PromptLifetime::class].turn = startedTurns.first()
        first.cancelAndJoin()
        val second = launchPrompt()
        runCurrent()

        // When
        store.clear()
        runCurrent()

        // Then
        assertEquals(2, startedTurns.size)
        second.cancel()
    }

    /**
     * 要求一次驗證，輪到它時開始系統的驗證，之後一直等到取消
     *
     * @receiver 執行測試的範圍
     * @return 等待驗證結果的工作
     */
    private fun TestScope.launchPrompt(): Job = launch {
        turns.withTurn { turn ->
            turn.promptStarted()
            startedTurns += turn
            awaitCancellation()
        }
    }
}
