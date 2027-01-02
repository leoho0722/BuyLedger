package com.leoho.buyledger.shared.presentation.aisummary

import com.leoho.buyledger.shared.capabilities.AICredential
import com.leoho.buyledger.shared.capabilities.AICredentialOrigin
import com.leoho.buyledger.shared.capabilities.AICredentialResolver
import com.leoho.buyledger.shared.capabilities.AICredentialResult
import com.leoho.buyledger.shared.capabilities.AIModelMenuRepository
import com.leoho.buyledger.shared.capabilities.AIModelSelection
import com.leoho.buyledger.shared.capabilities.AISummaryEvent
import com.leoho.buyledger.shared.capabilities.AISummaryGenerator
import com.leoho.buyledger.shared.capabilities.AISummaryRequest
import com.leoho.buyledger.shared.capabilities.AISummaryResult
import com.leoho.buyledger.shared.capabilities.NetworkFailure
import com.leoho.buyledger.shared.capabilities.provider
import com.leoho.buyledger.shared.capabilities.summaryEvents
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace
import com.leoho.buyledger.shared.presentation.Effect
import com.leoho.buyledger.shared.presentation.EffectKey
import com.leoho.buyledger.shared.presentation.EffectScope
import com.leoho.buyledger.shared.presentation.Next
import com.leoho.buyledger.shared.presentation.Reducer
import kotlinx.coroutines.async
import kotlinx.coroutines.coroutineScope
import kotlinx.coroutines.flow.filterIsInstance
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.flow.onEach
import kotlinx.coroutines.withTimeoutOrNull
import kotlin.time.Duration
import kotlin.time.Duration.Companion.seconds

/** 一次請求從送出到結束的時間上限 */
private val TIME_LIMIT: Duration = 30.seconds

/** 最多等待更新模型選單多久 */
private val MENU_WAIT: Duration = 5.seconds

/** 供應商拒絕憑證 */
private val REJECTED: AISummaryIntent = SummaryFailed(AISummaryFailure.Service(NetworkFailure.InvalidKey))

/** 供應商沒有給憑證需要的權限 */
private val DENIED: AISummaryIntent = SummaryFailed(AISummaryFailure.Service(NetworkFailure.PermissionDenied))

/** AI 摘要畫面副作用的鍵 */
internal enum class AISummaryEffectKey : EffectKey {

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
 * @property menus 後端提供的模型選單
 * @property selection 決定要用哪一個模型
 * @property prompt 已組好的摘要指令
 * @property providerId 供應商代碼
 * @property chosenModel 使用者選擇的模型；`null` 代表跟隨預設
 */
internal class AISummaryReducer(
    private val generator: AISummaryGenerator,
    private val credentials: AICredentialResolver,
    private val menus: AIModelMenuRepository,
    private val selection: AIModelSelection,
    private val prompt: String,
    private val providerId: String,
    private val chosenModel: String?,
) : Reducer<AISummaryState, AISummaryIntent, AISummaryOutput> {

    /**
     * 還沒有收到文字的狀態
     *
     * @return 產生中，摘要是空字串
     */
    override fun initialState(): AISummaryState = AISummaryState(summaryText = "", phase = AISummaryPhase.Streaming)

    /**
     * 處理一個意圖
     *
     * @param state 目前的狀態
     * @param intent 要處理的意圖
     * @return 新的狀態、要啟動或取消的副作用與要送出的輸出
     */
    override fun reduce(
        state: AISummaryState,
        intent: AISummaryIntent,
    ): Next<AISummaryState, AISummaryIntent, AISummaryOutput> = when (intent) {
        Started, AISummaryIntent.RetryRequested -> Next(initialState(), effects = listOf(streamSummary()))

        is SummaryTextReceived -> Next(state.copy(summaryText = state.summaryText + intent.text))

        SummaryRestarted -> Next(state.copy(summaryText = ""))

        is SummaryFinished -> Next(state.copy(phase = AISummaryPhase.Finished(intent.isTruncated)))

        is SummaryFailed -> Next(state.copy(phase = AISummaryPhase.Failed(intent.reason)))

        AISummaryIntent.CloseTapped -> Next(
            state,
            effects = listOf(Effect.Cancel(AISummaryEffectKey.STREAM_SUMMARY)),
            outputs = listOf(AISummaryOutput.CloseRequested),
        )
    }

    /**
     * 產生一次摘要，每段文字與最後的結果各回報成一個意圖
     *
     * @return 產生摘要的副作用
     */
    private fun streamSummary(): Effect<AISummaryIntent> = Effect.Run<AISummaryIntent>(
        key = AISummaryEffectKey.STREAM_SUMMARY,
        cancelInFlight = true,
        failureIntent = SummaryFailed(AISummaryFailure.Service(NetworkFailure.Unclassified)),
    ) {
        val ending = requestSummary()
        if (ending is SummaryFailed) reportLoadFailure(faultCode(ending.reason))
        emit(ending)
    }

    /**
     * 同時取得憑證與模型選單，兩者都有結果後產生摘要
     *
     * 選單更新失敗時以上次收到的決定模型；選單沒有這個供應商時不等後端的憑證，只使用自己的金鑰
     *
     * @return 完成、截斷或失敗的意圖，由呼叫端回報
     * @throws CancellationException 副作用被取消時
     */
    private suspend fun EffectScope<AISummaryIntent>.requestSummary(): AISummaryIntent = coroutineScope {
        val credential = async { credentials.resolve(providerId) }
        val lookup = menus.obtain(MENU_WAIT)
        lookup.failure?.let { reportLoadFailure("AIModelMenu ${it::class.simpleName}") }

        val menu = lookup.menu
        val result = if (menu != null && menu.provider(providerId) == null) {
            credential.cancel()
            credentials.resolveOwn(providerId)
        } else {
            credential.await()
        }
        summarize(result, selection.modelInUse(providerId, chosenModel, menu))
    }

    /**
     * 以取得的憑證產生摘要；發放的憑證被拒絕時換新並重做一次，使用者自己的金鑰只試一次
     *
     * @param result 取得憑證的結果
     * @param model 使用的模型
     * @return 完成、截斷或失敗的意圖
     * @throws CancellationException 副作用被取消時
     */
    private suspend fun EffectScope<AISummaryIntent>.summarize(
        result: AICredentialResult,
        model: String,
    ): AISummaryIntent {
        val first = when (result) {
            is AICredentialResult.Available -> result
            AICredentialResult.NotOffered -> return SummaryFailed(AISummaryFailure.NotOffered)
            is AICredentialResult.Failed -> return SummaryFailed(AISummaryFailure.Service(result.failure))
        }
        val ending = streamOnce(first.credential, model)
        return when (first.origin) {
            AICredentialOrigin.OWN ->
                if (ending == REJECTED || ending == DENIED) SummaryFailed(AISummaryFailure.OwnKeyRejected) else ending

            AICredentialOrigin.ISSUED ->
                if (ending == REJECTED) repeatWithNewCredential(rejected = first.credential, model) else ending
        }
    }

    /**
     * 換一個新的憑證並重做一次；新的也被拒絕時捨棄它，不再換新
     *
     * @param rejected 被供應商拒絕的憑證
     * @param model 使用的模型
     * @return 完成、截斷或失敗的意圖
     * @throws CancellationException 副作用被取消時
     */
    private suspend fun EffectScope<AISummaryIntent>.repeatWithNewCredential(
        rejected: AICredential,
        model: String,
    ): AISummaryIntent {
        val replacement = when (val result = credentials.replaceIssued(providerId, rejected)) {
            is AICredentialResult.Available -> result.credential
            AICredentialResult.NotOffered -> return SummaryFailed(AISummaryFailure.NotOffered)
            is AICredentialResult.Failed -> return SummaryFailed(AISummaryFailure.Service(result.failure))
        }
        emit(SummaryRestarted)
        val ending = streamOnce(replacement, model)
        if (ending == REJECTED) credentials.discardIssued(providerId, replacement)
        return ending
    }

    /**
     * 送出一次請求，把收到的文字逐段回報；時間上限從這裡開始計算，不含等待憑證與選單的時間
     *
     * 達到時間上限時取消產生器，等它返回後才有結果
     *
     * @param credential 這次請求使用的憑證
     * @param model 使用的模型
     * @return 完成、截斷或失敗的意圖；憑證被拒絕時是 [REJECTED]
     * @throws CancellationException 副作用被取消時
     */
    private suspend fun EffectScope<AISummaryIntent>.streamOnce(
        credential: AICredential,
        model: String,
    ): AISummaryIntent {
        val request = AISummaryRequest(prompt, providerId, model, credential)

        var hasContent = false
        val result = withTimeoutOrNull(TIME_LIMIT) {
            generator
                .summaryEvents(request)
                .onEach { event ->
                    if (event is AISummaryEvent.Chunk) {
                        emit(SummaryTextReceived(event.text))
                        // 文字進入狀態之後才算有內容，達到時間上限時兩者才一致
                        if (event.text.trimmedWhitespace().isNotEmpty()) hasContent = true
                    }
                }.filterIsInstance<AISummaryEvent.Finished>()
                .first()
                .result
        }

        return when (result) {
            // `null` 代表達到時間上限
            null, AISummaryResult.Completed ->
                if (hasContent) {
                    SummaryFinished(isTruncated = result == null)
                } else {
                    SummaryFailed(AISummaryFailure.EmptySummary)
                }

            is AISummaryResult.Failed -> SummaryFailed(AISummaryFailure.Service(result.failure))
        }
    }

    /**
     * 寫進紀錄的失敗種類
     *
     * @param reason 失敗的原因
     * @return 只有類別名稱，不含供應商回報的代碼與內容
     */
    private fun faultCode(reason: AISummaryFailure): String = when (reason) {
        is AISummaryFailure.Service -> "${reason.failure::class.simpleName}"
        else -> "${reason::class.simpleName}"
    }
}
