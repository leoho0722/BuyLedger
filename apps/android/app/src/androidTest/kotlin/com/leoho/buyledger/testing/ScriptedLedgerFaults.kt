@file:OptIn(SharedTestingApi::class)

package com.leoho.buyledger.testing

import com.leoho.buyledger.shared.bridge.LedgerAccess
import com.leoho.buyledger.shared.bridge.SharedTestingApi
import com.leoho.buyledger.shared.debugsupport.LedgerQueryFault
import com.leoho.buyledger.shared.debugsupport.LedgerQueryTarget
import com.leoho.buyledger.shared.debugsupport.LedgerWriteFault
import com.leoho.buyledger.shared.debugsupport.LedgerWriteTarget
import com.leoho.buyledger.shared.debugsupport.makeFaultyCampaignEdits
import com.leoho.buyledger.shared.debugsupport.makeFaultyLedgerQueryLoader
import com.leoho.buyledger.shared.debugsupport.makeFaultyLookupEdits
import com.leoho.buyledger.shared.debugsupport.makeFaultyOrderEdits
import java.util.concurrent.atomic.AtomicInteger

/**
 * 讓指定的讀取失敗，也能停在讀取中
 *
 * @param targets 受影響的讀取，其他讀取照常
 * @param times 失敗的次數，之後恢復正常；0 時只等待，不失敗
 * @property gate 每次受影響的讀取回覆之前等待的關卡；不等待時為 `null`
 */
class ScriptedQueryFault(
    vararg targets: LedgerQueryTarget,
    times: Int = Int.MAX_VALUE,
    private val gate: TestGate? = null,
) : LedgerQueryFault {

    /** 受影響的讀取 */
    private val targets = targets.toSet()

    /** 剩下的失敗次數 */
    private val failures = FailureCounter(times)

    /**
     * 決定這次讀取要不要失敗，等關卡放行才回覆
     *
     * @param target 要執行的讀取
     * @return 還有剩下的失敗次數時為 `true`
     */
    override suspend fun shouldFail(target: LedgerQueryTarget): Boolean {
        if (target !in targets) return false
        val isFailing = failures.consume()
        gate?.await()
        return isFailing
    }
}

/**
 * 讓指定的寫入失敗，也能停在寫入中
 *
 * @param targets 受影響的寫入，其他寫入照常
 * @param times 失敗的次數，之後恢復正常；0 時只等待，不失敗
 * @property gate 每次受影響的寫入開始之前等待的關卡；不等待時為 `null`
 */
class ScriptedWriteFault(
    vararg targets: LedgerWriteTarget,
    times: Int = Int.MAX_VALUE,
    private val gate: TestGate? = null,
) : LedgerWriteFault {

    /** 受影響的寫入 */
    private val targets = targets.toSet()

    /** 剩下的失敗次數 */
    private val failures = FailureCounter(times)

    /**
     * 決定這次寫入要不要失敗，等關卡放行才回覆
     *
     * @param target 要執行的寫入
     * @return 還有剩下的失敗次數時為 `true`
     */
    override suspend fun shouldFail(target: LedgerWriteTarget): Boolean {
        if (target !in targets) return false
        val isFailing = failures.consume()
        gate?.await()
        return isFailing
    }
}

/**
 * 合併幾個寫入失敗，讓不同的寫入各有自己的關卡，例如先回覆刪除、再回覆新增
 *
 * @param faults 依序詢問的寫入失敗
 * @return 其中一個要求失敗時就失敗
 */
fun combineFaults(vararg faults: LedgerWriteFault): LedgerWriteFault = object : LedgerWriteFault {

    /**
     * 依序詢問每一個，直到有一個要求失敗
     *
     * @param target 要執行的寫入
     * @return 是否失敗
     */
    override suspend fun shouldFail(target: LedgerWriteTarget): Boolean = faults.any { it.shouldFail(target) }
}

/**
 * 帳本的讀取與寫入要發生的失敗，交給 [TestInstallation.start]；失敗以外的讀寫都使用正式的資料庫
 *
 * @property query 讀取的失敗；照常讀取時為 `null`
 * @property write 寫入的失敗，各寫入目標見 [LedgerWriteTarget]；照常寫入時為 `null`
 */
class LedgerFaults(
    private val query: LedgerQueryFault? = null,
    private val write: LedgerWriteFault? = null,
) {

    /**
     * 讓畫面的 Store 讀寫帳本時發生這些失敗
     *
     * @param access 正式的讀寫方式
     * @return 只換掉有指定失敗的部分
     */
    internal fun applyTo(access: LedgerAccess): LedgerAccess = LedgerAccess(
        queryLoader = query?.let { makeFaultyLedgerQueryLoader(access.queryLoader, it) } ?: access.queryLoader,
        orderEdits = write?.let { makeFaultyOrderEdits(access.orderEdits, it) } ?: access.orderEdits,
        campaignEdits = write?.let { makeFaultyCampaignEdits(access.campaignEdits, it) } ?: access.campaignEdits,
        lookupEdits = write?.let { makeFaultyLookupEdits(access.lookupEdits, it) } ?: access.lookupEdits,
    )
}

/**
 * 計算還要失敗幾次，可以從任何執行緒使用
 *
 * @param times 失敗的次數
 */
private class FailureCounter(times: Int) {

    /** 剩下的次數 */
    private val remaining = AtomicInteger(times)

    /**
     * 用掉一次失敗
     *
     * @return 這次是否失敗；次數用完之後為 `false`
     */
    fun consume(): Boolean = remaining.getAndUpdate { if (it > 0) it - 1 else 0 } > 0
}
