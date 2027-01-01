package com.leoho.buyledger.shared.presentation.session

import com.leoho.buyledger.shared.capabilities.AppLaunchPreparer
import com.leoho.buyledger.shared.capabilities.LaunchReadiness
import com.leoho.buyledger.shared.capabilities.LaunchReadinessEmitter
import kotlinx.coroutines.channels.Channel

/** 由測試控制結果與執行過程的啟動準備平台 */
internal class MockSessionLaunchPreparer : AppLaunchPreparer {

    /** 目前的結果 */
    var current: LaunchReadiness = LaunchReadiness.Preparing(isUpdatingData = false)

    /** 要送出的結果；`close` 讓 [prepare] 返回 */
    val results: Channel<LaunchReadiness> = Channel(Channel.UNLIMITED)

    /** 收到的處置，依序記錄代碼與說明字串 */
    val resolutions: MutableList<Pair<String, String>> = mutableListOf()

    /** 執行處置時要做的事 */
    var whileResolving: suspend () -> Unit = {}

    /**
     * 測試指定的目前結果
     *
     * @return [current]
     */
    override fun currentReadiness(): LaunchReadiness = current

    /**
     * 換成新的結果並送出
     *
     * @param readiness 新的結果
     */
    fun report(readiness: LaunchReadiness) {
        current = readiness
        results.trySend(readiness)
    }

    /**
     * 送出 [results] 收到的結果
     *
     * @param emitter 接收結果的物件
     */
    override suspend fun prepare(emitter: LaunchReadinessEmitter) {
        for (readiness in results) {
            emitter.emit(readiness)
        }
    }

    /**
     * 記錄處置後執行 [whileResolving]
     *
     * @param resolutionCode 處置代碼
     * @param explanation 原因的說明字串
     */
    override suspend fun resolve(resolutionCode: String, explanation: String) {
        resolutions += resolutionCode to explanation
        whileResolving()
    }
}
