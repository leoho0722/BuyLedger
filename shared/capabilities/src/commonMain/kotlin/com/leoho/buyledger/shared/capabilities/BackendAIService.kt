package com.leoho.buyledger.shared.capabilities

import com.leoho.buyledger.shared.coremodel.callPlatform
import kotlin.coroutines.cancellation.CancellationException

/**
 * 後端發放的一份 AI 供應商憑證；只能留在記憶體
 *
 * @property type 憑證種類的原文，可能是這個版本不認得的
 * @property secret 憑證的內容
 * @property expiresAfterSeconds 幾秒後不可以再使用，從送出請求的時刻起算
 */
public data class IssuedAICredential(
    val type: String,
    val secret: SecretText,
    val expiresAfterSeconds: Long,
)

/** 向後端取得憑證的結果 */
public sealed interface AICredentialIssueResult {

    /**
     * 取得憑證
     *
     * @property credential 後端發放的憑證
     */
    public data class Issued(val credential: IssuedAICredential) : AICredentialIssueResult

    /**
     * 後端不再提供這個供應商；不是網路或驗證的錯誤，重試也不會成功
     *
     * 只有狀態碼 400 而且錯誤代碼是 `unsupported_provider` 時使用
     */
    public data object NotOffered : AICredentialIssueResult

    /**
     * 取得失敗
     *
     * @property failure 失敗的類別；回應讀不懂或憑證解不開時是 [NetworkFailure.Decoding]
     */
    public data class Failed(val failure: NetworkFailure) : AICredentialIssueResult
}

/**
 * 模型選單的一個模型
 *
 * @property id 模型代碼
 * @property name 顯示名稱
 */
public data class AIMenuModel(val id: String, val name: String)

/**
 * 模型選單的一個供應商
 *
 * @property id 供應商代碼
 * @property defaultModel 預設的模型代碼，一定在 [models] 內
 * @property models 可以選擇的模型，依顯示的順序
 */
public data class AIMenuProvider(
    val id: String,
    val defaultModel: String,
    val models: List<AIMenuModel>,
)

/** 向後端取得模型選單的結果 */
public sealed interface AIModelMenuResult {

    /**
     * 取得成功
     *
     * @property providers 回應中的全部供應商，依顯示的順序，包含這個版本不支援的
     */
    public data class Success(val providers: List<AIMenuProvider>) : AIModelMenuResult

    /**
     * 取得失敗
     *
     * @property failure 失敗的類別
     */
    public data class Failed(val failure: NetworkFailure) : AIModelMenuResult
}

/**
 * 平台向後端取得 AI 摘要的憑證與模型選單的能力
 *
 * 每次呼叫只做一次請求；保存、到期與重新取得由共用程式碼決定
 */
public interface BackendAIService {

    /**
     * 取得一個供應商的憑證，每次都使用新的金鑰對
     *
     * 種類不認得時照樣解開並交出原文
     *
     * @param providerId 供應商代碼
     * @return 憑證或失敗的原因
     */
    public suspend fun issueCredential(providerId: String): AICredentialIssueResult

    /**
     * 取得可以選擇的模型
     *
     * @return 模型選單或失敗的類別
     */
    public suspend fun fetchModelMenu(): AIModelMenuResult
}

/**
 * 取得一個供應商的憑證，平台丟出的錯誤也轉成失敗結果
 *
 * @param providerId 供應商代碼
 * @return 憑證或失敗的原因
 * @throws CancellationException 呼叫端被取消時
 */
public suspend fun BackendAIService.issueCredentialOrFailure(providerId: String): AICredentialIssueResult =
    callPlatform<AICredentialIssueResult>(
        onFailure = { AICredentialIssueResult.Failed(NetworkFailure.Unclassified) },
    ) {
        issueCredential(providerId)
    }

/**
 * 取得模型選單，平台丟出的錯誤也轉成失敗結果
 *
 * @return 模型選單或失敗的類別
 * @throws CancellationException 呼叫端被取消時
 */
public suspend fun BackendAIService.fetchModelMenuOrFailure(): AIModelMenuResult = callPlatform<AIModelMenuResult>(
    onFailure = { AIModelMenuResult.Failed(NetworkFailure.Unclassified) },
) {
    fetchModelMenu()
}
