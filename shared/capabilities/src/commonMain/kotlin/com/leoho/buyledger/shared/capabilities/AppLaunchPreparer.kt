package com.leoho.buyledger.shared.capabilities

import com.leoho.buyledger.shared.coremodel.callPlatform
import kotlin.coroutines.cancellation.CancellationException
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.channels.SendChannel
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.buffer
import kotlinx.coroutines.flow.cancellable
import kotlinx.coroutines.flow.channelFlow

/** 接收平台送出的啟動準備結果 */
public interface LaunchReadinessEmitter {

    /**
     * 送出一次結果；[AppLaunchPreparer.observe] 返回之前可以從任何執行緒呼叫
     *
     * @param readiness 目前的結果
     */
    public fun emit(readiness: LaunchReadiness)
}

/** 平台在主內容出現之前的啟動準備；結果會隨使用者的處置改變，所以持續通知，不是只回傳一次 */
public interface AppLaunchPreparer {

    /**
     * 目前的結果，只依已經知道的事判斷；第一個畫面與處置做完時使用
     *
     * 可能在任何執行緒呼叫，實作不可等待或切換 actor
     *
     * @return 目前的結果
     */
    public fun currentReadiness(): LaunchReadiness

    /**
     * 開始啟動準備並持續送出結果，直到被取消
     *
     * 先送出目前的結果，之後每次改變送出一次；使用者的處置造成的結果也由這裡送出。資料可用之前不可返回
     *
     * @param emitter 接收結果的物件；返回之後不可再呼叫
     */
    public suspend fun observe(emitter: LaunchReadinessEmitter)

    /**
     * 執行使用者選的處置，做完才返回；沒有做完時結果帶 `hasFailedResolution`
     *
     * 返回之前就知道的結果，要先更新 [currentReadiness] 並由 [observe] 送出
     *
     * 需要確認與解鎖的處置，呼叫前已經取得同意。目前的原因和 [explanation] 的不同時不執行
     *
     * @param resolutionCode [LaunchResolutionOption.code]
     * @param explanation 使用者做選擇時的 [LaunchReadiness.NeedsResolution.explanation]
     */
    public suspend fun resolve(resolutionCode: String, explanation: String)
}

/**
 * 把平台的啟動準備結果包成串流
 *
 * 平台返回或丟出錯誤時串流正常結束
 *
 * @return 開始收集時才呼叫 [AppLaunchPreparer.observe] 的串流
 */
public fun AppLaunchPreparer.launchReadiness(): Flow<LaunchReadiness> =
    channelFlow<LaunchReadiness> {
        val emitter = ChannelLaunchReadinessEmitter(channel)
        callPlatform(onFailure = {}) { observe(emitter) }
    }.buffer(Channel.UNLIMITED).cancellable()

/**
 * 執行使用者選的處置，平台丟出的錯誤轉成失敗
 *
 * @param resolutionCode [LaunchResolutionOption.code]
 * @param explanation 使用者做選擇時的 [LaunchReadiness.NeedsResolution.explanation]
 * @return 平台正常返回時為 `true`，丟出錯誤時為 `false`
 * @throws CancellationException 呼叫端被取消時
 */
public suspend fun AppLaunchPreparer.resolveOrFailure(resolutionCode: String, explanation: String): Boolean =
    callPlatform(onFailure = { false }) {
        resolve(resolutionCode, explanation)
        true
    }

/**
 * 把結果寫入通道的 [LaunchReadinessEmitter]
 *
 * @property channel 結果寫入的通道
 */
private class ChannelLaunchReadinessEmitter(
    private val channel: SendChannel<LaunchReadiness>,
) : LaunchReadinessEmitter {

    /**
     * 把結果寫入通道；串流已經結束時丟棄
     *
     * @param readiness 目前的結果
     */
    override fun emit(readiness: LaunchReadiness) {
        channel.trySend(readiness)
    }
}
