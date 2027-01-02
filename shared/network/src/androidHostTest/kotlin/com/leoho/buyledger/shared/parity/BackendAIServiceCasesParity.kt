package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.capabilities.AICredentialIssueResult
import com.leoho.buyledger.shared.capabilities.AIMenuProvider
import com.leoho.buyledger.shared.capabilities.AIModelMenuResult
import com.leoho.buyledger.shared.capabilities.NetworkFailure
import com.leoho.buyledger.shared.network.HttpBackendAIService
import com.leoho.buyledger.shared.network.SealedCredentialSample
import com.leoho.buyledger.shared.network.makeBackendClient
import kotlinx.serialization.SerialName
import kotlinx.serialization.Serializable

/** 取得 AI 憑證與模型選單的案例表：每一列是後端的回應，結果是解開的憑證、回應中的全部供應商或失敗的類別 */
internal object BackendAIServiceCasesParity :
    SuspendingParitySubject<BackendAIServiceCasesParity.Input, BackendAIServiceCasesParity.Expected>(
        Input.serializer(),
        Expected.serializer(),
    ) {

    /**
     * 以交給共用程式碼的實作讀取案例的回應，憑證以樣本的金鑰對解開
     *
     * @param input 案例輸入
     * @return 憑證、選單或失敗的類別
     */
    override suspend fun compute(input: Input): Expected {
        val backend = ParityBackend.answering(input.response)
        val sealedSample = SealedCredentialSample.load()
        val service = HttpBackendAIService(makeBackendClient(backend.engine), sealedSample::keyPair)
        return when (input.operation) {
            Operation.ISSUE_CREDENTIAL -> expected(service.issueCredential(requireNotNull(input.providerId)))
            Operation.FETCH_MODEL_MENU -> expected(service.fetchModelMenu())
        }
    }

    /**
     * 把取得憑證的結果寫成案例表的欄位
     *
     * @param result 取得憑證的結果
     * @return 案例結果
     */
    private fun expected(result: AICredentialIssueResult): Expected = when (result) {
        is AICredentialIssueResult.Issued -> {
            val credential = with(result.credential) { Credential(type, secret.reveal(), expiresAfterSeconds) }
            Expected(Outcome.ISSUED, credential, providers = null, failure = null)
        }

        AICredentialIssueResult.NotOffered -> Expected(Outcome.NOT_OFFERED, null, providers = null, failure = null)

        is AICredentialIssueResult.Failed -> expected(result.failure)
    }

    /**
     * 把取得模型選單的結果寫成案例表的欄位
     *
     * @param result 取得模型選單的結果
     * @return 案例結果
     */
    private fun expected(result: AIModelMenuResult): Expected = when (result) {
        is AIModelMenuResult.Success ->
            Expected(Outcome.MENU, credential = null, result.providers.map(::provider), failure = null)

        is AIModelMenuResult.Failed -> expected(result.failure)
    }

    /**
     * 把失敗寫成案例表的欄位
     *
     * @param failure 能力回報的失敗
     * @return 案例結果
     */
    private fun expected(failure: NetworkFailure): Expected =
        Expected(Outcome.FAILED, credential = null, providers = null, ParityNetworkFailure.of(failure))

    /**
     * 把選單的供應商寫成案例表的欄位
     *
     * @param provider 能力交出的供應商
     * @return 案例表的供應商
     */
    private fun provider(provider: AIMenuProvider): Provider =
        Provider(provider.id, provider.defaultModel, provider.models.map { Model(it.id, it.name) })

    /** 案例執行的操作 */
    @Serializable
    enum class Operation {

        /** 取得憑證 */
        @SerialName("issueCredential")
        ISSUE_CREDENTIAL,

        /** 取得模型選單 */
        @SerialName("fetchModelMenu")
        FETCH_MODEL_MENU,
    }

    /** 結果的種類 */
    @Serializable
    enum class Outcome {

        /** 取得憑證 */
        @SerialName("issued")
        ISSUED,

        /** 後端不再提供 */
        @SerialName("notOffered")
        NOT_OFFERED,

        /** 取得選單 */
        @SerialName("menu")
        MENU,

        /** 失敗 */
        @SerialName("failed")
        FAILED,
    }

    /**
     * 案例輸入
     *
     * @property operation 執行的操作
     * @property providerId 請求憑證的供應商；取得選單時為 `null`
     * @property response 後端對每個請求的回應；`null` 代表連線中斷
     */
    @Serializable
    class Input(
        val operation: Operation,
        val providerId: String?,
        val response: ParityHttpResponse?,
    )

    /**
     * 解開的憑證
     *
     * @property type 憑證種類的原文
     * @property secret 憑證的內容，是契約樣本裡假的文字
     * @property expiresAfterSeconds 幾秒後不可以再使用
     */
    @Serializable
    class Credential(
        val type: String,
        val secret: String,
        val expiresAfterSeconds: Long,
    )

    /**
     * 選單的一個模型
     *
     * @property id 模型代碼
     * @property name 顯示名稱
     */
    @Serializable
    class Model(val id: String, val name: String)

    /**
     * 選單的一個供應商
     *
     * @property id 供應商代碼
     * @property defaultModel 預設的模型代碼
     * @property models 可以選擇的模型
     */
    @Serializable
    class Provider(
        val id: String,
        val defaultModel: String,
        val models: List<Model>,
    )

    /**
     * 案例結果
     *
     * @property outcome 結果的種類
     * @property credential 取得的憑證；其他結果為 `null`
     * @property providers 回應中的全部供應商，包含 App 不支援的；其他結果為 `null`
     * @property failure 失敗的類別；其他結果為 `null`
     */
    @Serializable
    class Expected(
        val outcome: Outcome,
        val credential: Credential?,
        val providers: List<Provider>?,
        val failure: ParityNetworkFailure?,
    )
}
