package com.leoho.buyledger.shared.capabilities

import com.leoho.buyledger.shared.coremodel.callPlatform
import kotlinx.coroutines.channels.Channel
import kotlinx.coroutines.channels.SendChannel
import kotlinx.coroutines.flow.Flow
import kotlinx.coroutines.flow.buffer
import kotlinx.coroutines.flow.cancellable
import kotlinx.coroutines.flow.channelFlow

/**
 * 一次摘要請求
 *
 * @property prompt 已組好的摘要指令
 * @property providerId 供應商代碼
 * @property model 供應商的模型名稱
 * @property credential 送給供應商的憑證
 */
public data class AISummaryRequest(
    val prompt: String,
    val providerId: String,
    val model: String,
    val credential: AICredential,
) {

    /**
     * 轉成可以寫進紀錄與測試訊息的字串
     *
     * @return 指令含有訂單內容，只印長度；憑證由 [SecretText] 遮蔽
     */
    override fun toString(): String =
        "AISummaryRequest(prompt=${prompt.length} 字, providerId=$providerId, model=$model, credential=$credential)"
}

/** 一次摘要的整體結果 */
public sealed interface AISummaryResult {

    /** 供應商回覆結束 */
    public data object Completed : AISummaryResult

    /**
     * 失敗
     *
     * @property failure 失敗的類別；不是供應商或網路回報的錯誤時是 [NetworkFailure.Unclassified]
     */
    public data class Failed(val failure: NetworkFailure) : AISummaryResult
}

/** 接收產生器送出的文字片段 */
public interface AISummaryEmitter {

    /**
     * 送出一段文字；[AISummaryGenerator.generate] 返回之前可以從任何執行緒呼叫
     *
     * @param chunk 新的文字片段，依序接起來就是完整摘要
     */
    public fun emit(chunk: String)
}

/** 平台產生 AI 摘要的能力；整體時間上限與截斷由呼叫端處理 */
public interface AISummaryGenerator {

    /**
     * 產生摘要，文字片段經 [emitter] 送出
     *
     * 被取消時要中止請求並立刻返回
     *
     * @param request 摘要請求
     * @param emitter 接收片段的物件；返回之後不可再呼叫
     * @return 整體結果
     */
    public suspend fun generate(request: AISummaryRequest, emitter: AISummaryEmitter): AISummaryResult

    /**
     * 這個平台能不能產生摘要，和有沒有憑證無關
     *
     * @return 可以產生時為 `true`
     */
    public fun isAvailable(): Boolean
}

/** 摘要串流交付的內容 */
public sealed interface AISummaryEvent {

    /**
     * 一段新的文字
     *
     * @property text 文字片段
     */
    public data class Chunk(val text: String) : AISummaryEvent

    /**
     * 產生器已返回，串流的最後一個值
     *
     * @property result 整體結果
     */
    public data class Finished(val result: AISummaryResult) : AISummaryEvent
}

/**
 * 把產生器包成串流
 *
 * 取消收集時產生器跟著取消，之後的片段與結果都不交付
 *
 * @param request 摘要請求
 * @return 開始收集時才呼叫 [AISummaryGenerator.generate] 的串流
 */
public fun AISummaryGenerator.summaryEvents(request: AISummaryRequest): Flow<AISummaryEvent> =
    channelFlow<AISummaryEvent> {
        val emitter = ChannelAISummaryEmitter(channel)
        val result = callPlatform<AISummaryResult>(
            onFailure = { AISummaryResult.Failed(NetworkFailure.Unclassified) },
        ) {
            generate(request, emitter)
        }
        send(AISummaryEvent.Finished(result))
    }.buffer(Channel.UNLIMITED).cancellable()

/**
 * 把片段寫入通道的 [AISummaryEmitter]
 *
 * @property channel 片段寫入的通道
 */
private class ChannelAISummaryEmitter(private val channel: SendChannel<AISummaryEvent>) : AISummaryEmitter {

    /**
     * 把片段寫入通道；串流已經結束時丟棄
     *
     * @param chunk 文字片段
     */
    override fun emit(chunk: String) {
        channel.trySend(AISummaryEvent.Chunk(chunk))
    }
}
