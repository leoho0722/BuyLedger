package com.leoho.buyledger.platform

import com.leoho.buyledger.shared.capabilities.AiCredential
import com.leoho.buyledger.shared.capabilities.AiCredentialType
import com.leoho.buyledger.shared.capabilities.AiSummaryEmitter
import com.leoho.buyledger.shared.capabilities.AiSummaryGenerator
import com.leoho.buyledger.shared.capabilities.AiSummaryProviderOption
import com.leoho.buyledger.shared.capabilities.AiSummaryRequest
import com.leoho.buyledger.shared.capabilities.AiSummaryResult
import com.leoho.buyledger.shared.capabilities.NetworkFailure
import io.github.leoho0722.lkaikit.LKAIChatClient
import io.github.leoho0722.lkaikit.LKAIChatRequest
import io.github.leoho0722.lkaikit.LKAIChatStreamEvent
import io.github.leoho0722.lkaikit.LKAIException
import io.github.leoho0722.lkaikit.LKAIFinishReason
import io.github.leoho0722.lkaikit.LKAIMessage
import io.github.leoho0722.lkaikit.LKAIMessageRole
import io.github.leoho0722.lkaikit.anthropic.LKAnthropicClient
import io.ktor.client.engine.HttpClientEngine

/** 輸出的上限，供應商規定要填；思考的內容也算在內，實際長度由共用程式碼的時間上限決定 */
private const val MAX_OUTPUT_TOKENS = 16_000

/**
 * 經 LKAIKit 呼叫供應商，以串流產生 AI 摘要；時間上限與截斷由共用程式碼處理
 *
 * @property engine 送出請求的 engine，由呼叫端擁有，這裡不關閉
 * @property logWarning 記錄失敗的種類，不含憑證、指令與模型的回覆
 */
internal class LkaiSummaryGenerator(
    private val engine: HttpClientEngine,
    private val logWarning: (String) -> Unit,
) : AiSummaryGenerator {

    /**
     * 產生摘要，文字片段經 [emitter] 送出；被取消時請求一起中止
     *
     * @param request 摘要請求
     * @param emitter 接收片段的物件
     * @return 整體結果
     */
    override suspend fun generate(request: AiSummaryRequest, emitter: AiSummaryEmitter): AiSummaryResult {
        val client = makeClient(request)
        if (client == null) {
            logWarning("AI 摘要無法啟動：認不得的供應商 ${request.providerId}")
            return AiSummaryResult.Failed(NetworkFailure.Unclassified)
        }
        val chatRequest = LKAIChatRequest(
            model = request.model,
            messages = listOf(LKAIMessage(LKAIMessageRole.USER, request.prompt)),
            maxOutputTokens = MAX_OUTPUT_TOKENS,
        )
        return try {
            client.stream(chatRequest).collect { handle(it, emitter) }
            AiSummaryResult.Completed
        } catch (error: LKAIException) {
            // `message` 是每個種類固定的說明；其他欄位與 `cause` 可能引用使用者的內容或網址，不記錄
            logWarning("AI 摘要串流失敗：${error.message}")
            AiSummaryResult.Failed(networkFailure(error))
        }
    }

    /**
     * 這個平台能不能產生摘要
     *
     * @return 一律為 `true`，和有沒有憑證無關
     */
    override fun isAvailable(): Boolean = true

    /**
     * 建立供應商的用戶端；新增供應商時在這裡加對應的分支
     *
     * @param request 摘要請求
     * @return 供應商的用戶端；認不得供應商時為 `null`
     */
    private fun makeClient(request: AiSummaryRequest): LKAIChatClient? = when (request.providerId) {
        AiSummaryProviderOption.ANTHROPIC.id -> makeAnthropicClient(request.credential)
        else -> null
    }

    /**
     * 建立 Anthropic 的用戶端
     *
     * @param credential 憑證，種類決定放進哪一個標頭
     * @return Anthropic 的用戶端
     */
    private fun makeAnthropicClient(credential: AiCredential): LKAIChatClient {
        val secret = credential.secret.reveal()
        return when (credential.type) {
            AiCredentialType.ACCESS_TOKEN -> LKAnthropicClient.withAccessToken(accessToken = secret, engine = engine)
            AiCredentialType.API_KEY -> LKAnthropicClient(apiKey = secret, engine = engine)
        }
    }

    /**
     * 處理一個串流事件
     *
     * @param event LKAIKit 交出的事件，種類可能增加，認不得時略過
     * @param emitter 接收片段的物件
     */
    private fun handle(event: LKAIChatStreamEvent, emitter: AiSummaryEmitter) {
        when (event) {
            is LKAIChatStreamEvent.TextDelta -> if (event.text.isNotEmpty()) emitter.emit(event.text)
            is LKAIChatStreamEvent.Finished -> {
                val reason = event.completion.finishReason
                if (reason != LKAIFinishReason.COMPLETED) logWarning("AI 摘要未完整結束：$reason")
            }
        }
    }

    /**
     * 把 LKAIKit 的錯誤轉成共用的失敗類別
     *
     * @param error LKAIKit 丟出的錯誤，種類可能增加
     * @return 對應的類別，和 iOS 相同
     */
    private fun networkFailure(error: LKAIException): NetworkFailure = when (error) {
        is LKAIException.InvalidApiKey -> NetworkFailure.InvalidKey
        is LKAIException.PermissionDenied -> NetworkFailure.PermissionDenied
        is LKAIException.QuotaExceeded -> NetworkFailure.QuotaExceeded
        is LKAIException.RateLimited -> NetworkFailure.Http(statusCode = 429)
        is LKAIException.ServiceUnavailable -> NetworkFailure.Http(error.statusCode)
        is LKAIException.InvalidRequest -> NetworkFailure.Api(code = "invalid_request")
        is LKAIException.Refused -> NetworkFailure.Api(code = "refused")
        is LKAIException.Transport -> NetworkFailure.Transport
        is LKAIException.InvalidResponse -> NetworkFailure.Decoding
        else -> NetworkFailure.Api(code = "unknown")
    }
}
