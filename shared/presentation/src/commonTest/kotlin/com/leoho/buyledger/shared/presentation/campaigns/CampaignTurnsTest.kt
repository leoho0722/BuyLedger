@file:OptIn(ExperimentalCoroutinesApi::class)

package com.leoho.buyledger.shared.presentation.campaigns

import kotlin.test.Test
import kotlin.test.assertEquals
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.ExperimentalCoroutinesApi
import kotlinx.coroutines.launch
import kotlinx.coroutines.test.runTest

/** 測試 [CampaignTurns]：同一個開團的工作依序執行 */
class CampaignTurnsTest {

    /** 受測物件 */
    private val turns = CampaignTurns()

    /** 驗證同一個開團的工作依要求的順序執行，全部完成後不保留這個開團 */
    @Test
    fun inTurn_同一開團的多個工作_依序執行且完成後不保留() = runTest {
        // Given
        val gate = CompletableDeferred<Unit>()
        val finished = mutableListOf<Int>()
        launch {
            turns.inTurn("A") {
                gate.await()
                finished.add(1)
            }
        }
        launch { turns.inTurn("A") { finished.add(2) } }
        launch { turns.inTurn("A") { finished.add(3) } }
        testScheduler.runCurrent()
        assertEquals(emptyList(), finished)
        assertEquals(1, turns.activeCampaignCount)

        // When
        gate.complete(Unit)
        testScheduler.runCurrent()

        // Then
        assertEquals(listOf(1, 2, 3), finished)
        assertEquals(0, turns.activeCampaignCount)
    }
}
