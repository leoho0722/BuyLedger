package com.leoho.buyledger.shared.capabilities

/**
 * 憑證的種類，決定用哪一個標頭送給供應商
 *
 * @property contractValue 後端回應中的寫法
 */
public enum class AiCredentialType(internal val contractValue: String) {

    /** 短效 token，放在 `Authorization: Bearer` 標頭 */
    ACCESS_TOKEN("access_token"),

    /** API Key，放在供應商的 API Key 標頭 */
    API_KEY("api_key"),
    ;

    /** 後端回應的判讀 */
    internal companion object {

        /**
         * 依後端回應中的寫法找出種類
         *
         * @param contractValue 後端回應中的寫法
         * @return 憑證的種類；不認得時為 `null`
         */
        fun find(contractValue: String): AiCredentialType? =
            entries.firstOrNull { it.contractValue == contractValue }
    }
}

/**
 * 可以送給供應商的憑證
 *
 * @property type 憑證的種類
 * @property secret 憑證的內容
 */
public data class AiCredential(val type: AiCredentialType, val secret: SecretText)

/** 憑證的來源，決定被供應商拒絕時怎麼處理 */
public enum class AiCredentialOrigin {

    /** 使用者自己的金鑰，只有使用者能更換 */
    OWN,

    /** 後端發放，可以換一個新的 */
    ISSUED,
}

/** 取得憑證的結果 */
public sealed interface AiCredentialResult {

    /**
     * 有可以使用的憑證
     *
     * @property credential 憑證
     * @property origin 憑證的來源
     */
    public data class Available(val credential: AiCredential, val origin: AiCredentialOrigin) : AiCredentialResult

    /** 後端不再對這個版本的 App 提供，重試也不會成功 */
    public data object NotOffered : AiCredentialResult

    /**
     * 取得失敗
     *
     * @property failure 失敗的類別；換新時後端仍給被拒絕的憑證，是 [NetworkFailure.InvalidKey]
     */
    public data class Failed(val failure: NetworkFailure) : AiCredentialResult
}
