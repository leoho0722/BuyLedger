package com.leoho.buyledger.launch

import com.leoho.buyledger.shared.data.CreateDatabaseResult
import com.leoho.buyledger.shared.data.IntegrityCheckResult
import com.leoho.buyledger.shared.data.MoveLedgerAsideResult
import com.leoho.buyledger.shared.data.OpenDatabaseResult
import java.io.File

/**
 * 依測試的設定回報結果，並依序記下呼叫的 [LaunchLedger]；移開時真的建立目標目錄
 *
 * @property openResult 開啟既有帳本的結果，測試可以在途中更換
 * @property createResult 建立空帳本的結果
 * @property checkResult 完整性檢查的結果
 * @property moveResults 每次移開依序回報的結果；用完之後都是 [MoveLedgerAsideResult.MOVED]
 * @property isDatabaseFilePresent 原本的位置有沒有資料庫檔案；移開之後依結果改變
 * @property onMove 移開的當下執行，用來確認之前已經做好的事
 */
class MockLaunchLedger(
    var openResult: OpenDatabaseResult = OpenDatabaseResult.Opened,
    private val createResult: CreateDatabaseResult = CreateDatabaseResult.Created,
    private val checkResult: IntegrityCheckResult = IntegrityCheckResult.PASSED,
    private val moveResults: ArrayDeque<MoveLedgerAsideResult> = ArrayDeque(),
    private var isDatabaseFilePresent: Boolean = true,
    private val onMove: () -> Unit = {},
) : LaunchLedger {

    /** 依序呼叫過的函式名稱 */
    val calls = mutableListOf<String>()

    /** 每次移開的目標 */
    val moveTargets = mutableListOf<File>()

    /**
     * 不記下呼叫：它不開啟帳本
     *
     * @return [isDatabaseFilePresent]
     */
    override fun hasDatabaseFile(): Boolean = isDatabaseFilePresent

    /**
     * 記下呼叫
     *
     * @return [openResult]
     */
    override suspend fun openExisting(): OpenDatabaseResult {
        calls += "openExisting"
        return openResult
    }

    /**
     * 記下呼叫
     *
     * @return [createResult]
     */
    override suspend fun create(): CreateDatabaseResult {
        calls += "create"
        return createResult
    }

    /**
     * 記下呼叫
     *
     * @return [checkResult]；移開之後是新的帳本，一律通過
     */
    override suspend fun checkIntegrity(): IntegrityCheckResult {
        calls += "checkIntegrity"
        return if (moveTargets.isEmpty()) checkResult else IntegrityCheckResult.PASSED
    }

    /** 記下呼叫 */
    override suspend fun cleanUpPhotos() {
        calls += "cleanUpPhotos"
    }

    /**
     * 記下呼叫與目標
     *
     * @param target 移開後的目錄
     * @return [moveResults] 的下一個
     */
    override suspend fun moveAside(target: File): MoveLedgerAsideResult {
        onMove()
        calls += "moveAside"
        moveTargets += target
        val result = moveResults.removeFirstOrNull() ?: MoveLedgerAsideResult.MOVED
        if (result != MoveLedgerAsideResult.DIRECTORY_NOT_MOVED) {
            target.mkdirs()
            isDatabaseFilePresent = result == MoveLedgerAsideResult.MOVED
        }
        return result
    }
}
