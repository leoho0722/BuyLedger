package com.leoho.buyledger.launch

import com.leoho.buyledger.shared.data.LaunchLedger
import com.leoho.buyledger.shared.data.LaunchLedgerContents
import com.leoho.buyledger.shared.data.LaunchLedgerResult
import com.leoho.buyledger.shared.data.MoveLedgerAsideResult
import java.io.File

/**
 * 依測試的設定回報結果，並依序記下呼叫的 [LaunchLedger]；移開時真的建立目標目錄
 *
 * @property openResult 開啟並檢查既有帳本的結果，測試可以在途中更換；建立或移開成功之後是新的帳本，一律可以使用
 * @property createResult 建立空帳本的結果，測試可以在途中更換
 * @property moveResults 每次移開依序回報的結果；用完之後都是 [MoveLedgerAsideResult.MOVED]
 * @property isDatabaseFilePresent 原本的位置有沒有資料庫檔案；建立或移開之後依結果改變
 * @property onCall 每次呼叫的當下以函式名稱執行，用來確認之前已經做好的事，或讓呼叫停在途中
 */
class MockLaunchLedger(
    var openResult: LaunchLedgerResult = LaunchLedgerResult.Usable,
    var createResult: LaunchLedgerResult = LaunchLedgerResult.Usable,
    private val moveResults: ArrayDeque<MoveLedgerAsideResult> = ArrayDeque(),
    var isDatabaseFilePresent: Boolean = true,
    private val onCall: suspend (String) -> Unit = {},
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
    override suspend fun openAndCheck(): LaunchLedgerResult {
        record("openAndCheck")
        return openResult
    }

    /**
     * 記下呼叫
     *
     * @return [createResult]
     */
    override suspend fun create(): LaunchLedgerResult {
        record("create")
        if (createResult == LaunchLedgerResult.Usable) {
            isDatabaseFilePresent = true
            openResult = LaunchLedgerResult.Usable
        }
        return createResult
    }

    /** 記下呼叫 */
    override suspend fun cleanUpPhotos() {
        record("cleanUpPhotos")
    }

    /**
     * 記下呼叫
     *
     * @return 一律有訂單，照片也都在
     */
    override suspend fun checkContents(): LaunchLedgerContents {
        record("checkContents")
        return LaunchLedgerContents.COMPLETE
    }

    /**
     * 記下呼叫與目標
     *
     * @param targetDirectory 移開後的目錄路徑
     * @return [moveResults] 的下一個
     */
    override suspend fun moveAside(targetDirectory: String): MoveLedgerAsideResult {
        val target = File(targetDirectory)
        record("moveAside")
        moveTargets += target
        val result = moveResults.removeFirstOrNull() ?: MoveLedgerAsideResult.MOVED
        if (result != MoveLedgerAsideResult.DIRECTORY_NOT_MOVED) {
            target.mkdirs()
            isDatabaseFilePresent = result == MoveLedgerAsideResult.MOVED
        }
        if (result == MoveLedgerAsideResult.MOVED) openResult = LaunchLedgerResult.Usable
        return result
    }

    /**
     * 記下呼叫的函式，再執行 [onCall]
     *
     * @param name 函式名稱
     */
    private suspend fun record(name: String) {
        calls += name
        onCall(name)
    }
}
