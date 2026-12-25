package com.leoho.buyledger.shared.presentation.campaigns

import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock

/**
 * 讓同一個開團的行事曆提醒一次只處理一個，先到先處理；不同開團互不等待
 *
 * 整個 App 共用一個實例，兩個視窗同時要求同一個開團時才不會建立兩個事件；只在主執行緒使用
 */
public class CampaignReminderQueue {

    /** 有工作正在處理或等待的開團，以開團識別碼對應 */
    private val turns = mutableMapOf<String, Turn>()

    /** 有工作正在處理或等待的開團數量 */
    internal val activeCampaignCount: Int
        get() = turns.size

    /**
     * 輪到 [campaignId] 時執行 [work]
     *
     * [work] 內不可以再排同一個開團，會永遠等不到
     *
     * @param T [work] 回傳值的型別
     * @param campaignId 開團的識別碼
     * @param work 輪到時執行的工作
     * @return [work] 的回傳值
     */
    internal suspend fun <T> inTurn(campaignId: String, work: suspend () -> T): T {
        val turn = turns.getOrPut(campaignId) { Turn() }
        turn.requestCount += 1
        try {
            return turn.mutex.withLock { work() }
        } finally {
            turn.requestCount -= 1
            if (turn.requestCount == 0) turns.remove(campaignId)
        }
    }

    /** 一個開團的順位 */
    private class Turn {

        /** 依要求的順序放行 */
        val mutex = Mutex()

        /** 正在處理與等待中的工作數量 */
        var requestCount = 0
    }
}
