package com.leoho.buyledger.shared.presentation.aisummary

import com.leoho.buyledger.shared.capabilities.AiCredential
import com.leoho.buyledger.shared.capabilities.AiCredentialOrigin
import com.leoho.buyledger.shared.capabilities.AiCredentialResolver
import com.leoho.buyledger.shared.capabilities.AiCredentialResult
import com.leoho.buyledger.shared.capabilities.AiSummaryEvent
import com.leoho.buyledger.shared.capabilities.AiSummaryGenerator
import com.leoho.buyledger.shared.capabilities.AiSummaryRequest
import com.leoho.buyledger.shared.capabilities.AiSummaryResult
import com.leoho.buyledger.shared.capabilities.NetworkFailure
import com.leoho.buyledger.shared.capabilities.summaryEvents
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.EffectScope
import com.leoho.buyledger.shared.presentation.Next
import com.leoho.buyledger.shared.presentation.Reducer
import kotlin.time.Duration
import kotlin.time.Duration.Companion.seconds
import kotlinx.coroutines.flow.filterIsInstance
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.onEach
import kotlinx.coroutines.withTimeoutOrNull

/** 一次請求從送出到結束的時間上限 */
private val TIME_LIMIT: Duration = 30.seconds

/** 供應商拒絕憑證 */
private val REJECTED: AiSummaryIntent = SummaryFailed(AiSummaryFailure.Service(NetworkFailure.InvalidKey))

/** AI 摘要畫面副作用的鍵 */
internal enum class AiSummaryEffectKey : EffectKey {

    /** 產生一次摘要；重試時取消上一次 */
    STREAM_SUMMARY,
}

/**
 * AI 摘要畫面的邏輯：向供應商要求摘要，累加收到的文字，並決定完成、截斷或失敗
 *
 * 摘要指令只留在這裡，憑證只留在一次請求裡，兩者都不進入狀態、意圖與紀錄
 *
 * @property generator 產生摘要的平台能力
 * @property credentials 決定要用哪一個憑證
 * @property prompt 已組好的摘要指令
 * @property providerId 供應商代碼
 * @property model 供應商的模型名稱
 */
internal class AiSummaryReducer(
    private val generator: AiSummaryGenerator,
    private val credentials: AiCredentialResolver,
    private val prompt: String,
    private val providerId: String,
    private val model: String,
) : Reducer<AiSummaryState, AiSummaryIntent, AiSummaryOutput> {

    /**
     * 還沒有收到文字的狀態
     *
     * @return 產生中，摘要是空字串
     */
    override fun initialState(): AiSummaryState = AiSummaryState(summaryText = "", phase = AiSummaryPhase.Streaming)

    /**
     * 處理一個意圖
     *
     * @param state 目前的狀態
     * @param intent 要處理的意圖
     * @return 新的狀態、要啟動或取消的副作用與要送出的輸出
     */
    override fun reduce(
        state: AiSummaryState,
        intent: AiSummaryIntent,
    ): Next<AiSummaryState, AiSummaryIntent, AiSummaryOutput> = when (intent) {
        Started, AiSummaryIntent.RetryRequested -> Next(initialState(), effects = listOf(streamSummary()))
        is SummaryTextReceived -> Next(state.copy(summaryText = state.summaryText + intent.text))
        SummaryRestarted -> Next(state.copy(summaryText = ""))
        is SummaryFinished -> Next(state.copy(phase = AiSummaryPhase.Finished(intent.isTruncated)))
        is SummaryFailed -> Next(state.copy(phase = AiSummaryPhase.Failed(intent.reason)))
        AiSummaryIntent.CloseTapped -> Next(
            state,
            effects = listOf(Effect.Cancel(AiSummaryEffectKey.STREAM_SUMMARY)),
            outputs = listOf(AiSummaryOutput.CloseRequested),
        )
    }

    /**
     * 產生一次摘要，每段文字與最後的結果各回報成一個意圖
     *
     * @return 產生摘要的副作用
     */
    private fun streamSummary(): Effect<AiSummaryIntent> = Effect.Run<AiSummaryIntent>(
        key = AiSummaryEffectKey.STREAM_SUMMARY,
        cancelInFlight = true,
        failureIntent = SummaryFailed(AiSummaryFailure.Service(NetworkFailure.Unclassified)),
    ) {
        val ending = requestSummary()
        if (ending is SummaryFailed) reportLoadFailure(faultCode(ending.reason))
        emit(ending)
    }

    /**
     * 取得憑證後產生摘要；發放的憑證被拒絕時換新並重做一次
     *
     * @return 完成、截斷或失敗的意圖，由呼叫端回報
     * @throws CancellationException 副作用被取消時
     */
    private suspend fun EffectScope<AiSummaryIntent>.requestSummary(): AiSummaryIntent {
        val first = when (val result = credentials.resolve(providerId)) {
            is AiCredentialResult.Available -> result
            AiCredentialResult.NotOffered -> return SummaryFailed(AiSummaryFailure.NotOffered)
            is AiCredentialResult.Failed -> return SummaryFailed(AiSummaryFailure.Service(result.failure))
        }
        val ending = streamOnce(first.credential)
        if (ending != REJECTED) return ending
        return when (first.origin) {
            AiCredentialOrigin.ISSUED -> repeatWithNewCredential(rejected = first.credential)
        }
    }

    /**
     * 換一個新的憑證並重做一次；新的也被拒絕時捨棄它，不再換新
     *
     * @param rejected 被供應商拒絕的憑證
     * @return 完成、截斷或失敗的意圖
     * @throws CancellationException 副作用被取消時
     */
    private suspend fun EffectScope<AiSummaryIntent>.repeatWithNewCredential(rejected: AiCredential): AiSummaryIntent {
        val replacement = when (val result = credentials.replaceIssued(providerId, rejected)) {
            is AiCredentialResult.Available -> result.credential
            AiCredentialResult.NotOffered -> return SummaryFailed(AiSummaryFailure.NotOffered)
            is AiCredentialResult.Failed -> return SummaryFailed(AiSummaryFailure.Service(result.failure))
        }
        emit(SummaryRestarted)
        val ending = streamOnce(replacement)
        if (ending == REJECTED) credentials.discardIssued(providerId, replacement)
        return ending
    }

    /**
     * 送出一次請求，把收到的文字逐段回報；時間上限從這裡開始計算，不含等待憑證的時間
     *
     * 達到時間上限時取消產生器，等它返回後才有結果
     *
     * @param credential 這次請求使用的憑證
     * @return 完成、截斷或失敗的意圖；憑證被拒絕時是 [REJECTED]
     * @throws CancellationException 副作用被取消時
     */
    private suspend fun EffectScope<AiSummaryIntent>.streamOnce(credential: AiCredential): AiSummaryIntent {
        val request = AiSummaryRequest(prompt, providerId, model, credential)

        var hasContent = false
        val result = withTimeoutOrNull(TIME_LIMIT) {
            generator.summaryEvents(request)
                .onEach { event ->
                    if (event is AiSummaryEvent.Chunk) {
                        emit(SummaryTextReceived(event.text))
                        // 文字進入狀態之後才算有內容，達到時間上限時兩者才一致
                        if (event.text.trimmedWhitespace().isNotEmpty()) hasContent = true
                    }
                }
                .filterIsInstance<AiSummaryEvent.Finished>()
                .first()
                .result
        }

        return when (result) {
            // `null` 代表達到時間上限
            null, AiSummaryResult.Completed ->
                if (hasContent) {
                    SummaryFinished(isTruncated = result == null)
                } else {
                    SummaryFailed(AiSummaryFailure.EmptySummary)
                }
            is AiSummaryResult.Failed -> SummaryFailed(AiSummaryFailure.Service(result.failure))
        }
    }

    /**
     * 寫進紀錄的失敗種類
     *
     * @param reason 失敗的原因
     * @return 只有類別名稱，不含供應商回報的代碼與內容
     */
    private fun faultCode(reason: AiSummaryFailure): String = when (reason) {
        is AiSummaryFailure.Service -> "${reason.failure::class.simpleName}"
        else -> "${reason::class.simpleName}"
    }
}
