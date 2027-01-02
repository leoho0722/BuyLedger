package com.leoho.buyledger.shared.network

import kotlinx.serialization.Serializable

/** 匯率文字的寫法：1 至 15 位整數，可以再接 1 至 20 位小數，除了單獨的 `0` 之外不以 0 開頭 */
private val ratePattern = Regex("(0|[1-9][0-9]{0,14})(\\.[0-9]{1,20})?")

/**
 * 匯率的回應；`nextUpdateAt` 沒有使用，所以不讀取，缺少時也能使用
 *
 * @property base 基準幣別代碼
 * @property updatedAt 供應商公布匯率的時間 (Unix 秒)
 * @property source 匯率供應商的顯示名稱；後端沒有提供時為 `null`
 * @property rates 幣別代碼對匯率文字，1 單位的 [base] 等於多少該幣別；保留回應的原文
 * @throws IllegalArgumentException [rates] 有不符合契約的寫法時
 */
@Serializable
internal data class ExchangeRatesResponse(
    val base: String,
    val updatedAt: Long,
    val source: String? = null,
    val rates: Map<String, String>,
) {

    init {
        require(rates.values.all(::isRateText)) { "匯率的寫法不符合契約" }
    }
}

/**
 * 幣別清單的回應；`updatedAt` 沒有使用，所以不讀取，缺少時也能使用
 *
 * @property codes 幣別代碼，由小到大排序
 */
@Serializable
internal data class CurrenciesResponse(val codes: List<String>)

/**
 * AI 模型選單的回應
 *
 * @property providers 可以選擇的供應商，依顯示的順序
 */
@Serializable
internal data class AIModelsResponse(val providers: List<AIModelProvider>)

/**
 * 模型選單的一個供應商
 *
 * @property id 供應商代碼
 * @property defaultModel 預設的模型代碼，一定在 [models] 內
 * @property models 可以選擇的模型，依顯示的順序
 */
@Serializable
internal data class AIModelProvider(
    val id: String,
    val defaultModel: String,
    val models: List<AIModel>,
)

/**
 * 模型選單的一個模型
 *
 * @property id 模型代碼
 * @property name 顯示名稱
 */
@Serializable
internal data class AIModel(val id: String, val name: String)

/**
 * AI 憑證的回應；`provider` 不讀取，密封的內容已經綁定請求的供應商
 *
 * @property credentialType 憑證種類的原文
 * @property sealedKey 密封的憑證，以 [AICredentialKeyPair.open] 解開
 * @property expiresAfter 幾秒後不可以再使用
 */
@Serializable
internal data class AICredentialsResponse(
    val credentialType: String,
    val sealedKey: String,
    val expiresAfter: Long,
)

/**
 * 錯誤的回應
 *
 * @property error 錯誤的內容
 */
@Serializable
internal data class ErrorResponse(val error: ErrorDetail)

/**
 * 錯誤的內容；`message` 只供診斷，不讀取
 *
 * @property code 錯誤代碼
 */
@Serializable
internal data class ErrorDetail(val code: String)

/**
 * 檢查整段文字是不是契約規定的匯率寫法，規則見 `shared/backend-contract/README.md`「匯率字串」
 *
 * @param text 回應的匯率文字
 * @return 寫法符合而且大於 0 時為 `true`
 */
private fun isRateText(text: String): Boolean = ratePattern.matches(text) && text.any { it in '1'..'9' }
