package com.leoho.buyledger.shared.capabilities

import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.awaitCancellation
import kotlinx.coroutines.channels.Channel

/** 由測試控制結果、結束與失敗的啟動準備平台 */
internal class MockAppLaunchPreparer : AppLaunchPreparer {

    /** 要送出的結果；`close` 讓 [prepare] 返回，帶原因的 `close` 讓它丟出錯誤 */
    val source: Channel<LaunchReadiness> = Channel(Channel.UNLIMITED)

    /** [prepare] 是否收到取消 */
    var isCancelled: Boolean = false
        private set

    /** 收到的處置，依序記錄代碼與說明字串 */
    val resolutions: MutableList<Pair<String, String>> = mutableListOf()

    /** 執行處置時丟出的錯誤；`null` 代表正常返回 */
    var resolutionFailure: Throwable? = null

    /** 執行處置時是否停著不返回 */
    var holdsResolution: Boolean = false

    /**
     * 固定回傳還在判斷
     *
     * @return 還在判斷的結果
     */
    override fun currentReadiness(): LaunchReadiness = LaunchReadiness.Preparing(isUpdatingData = false)

    /**
     * 送出 [source] 收到的結果
     *
     * @param emitter 接收結果的物件
     * @throws CancellationException 被取消時
     */
    override suspend fun prepare(emitter: LaunchReadinessEmitter) {
        try {
            for (readiness in source) {
                emitter.emit(readiness)
            }
        } catch (error: CancellationException) {
            isCancelled = true
            // 模擬取消之後平台才送出的結果
            emitter.emit(LaunchReadiness.RelaunchRequired)
            throw error
        }
    }

    /**
     * 記錄處置後依設定返回、丟出錯誤或停住
     *
     * @param resolutionCode 處置代碼
     * @param explanation 原因的說明字串
     */
    override suspend fun resolve(resolutionCode: String, explanation: String) {
        resolutions += resolutionCode to explanation
        resolutionFailure?.let { throw it }
        if (holdsResolution) awaitCancellation()
    }
}
