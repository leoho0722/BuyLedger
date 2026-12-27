package com.leoho.buyledger.shared.network

import kotlinx.serialization.Serializable
import kotlinx.serialization.json.Json

/**
 * 取得 AI 憑證的請求內容
 *
 * @property provider 供應商代碼
 * @property publicKey 這一次請求的公鑰，32 bytes 的 Base64
 */
@Serializable
internal data class AiCredentialsRequest(val provider: String, val publicKey: String) {

    /**
     * 轉成請求內容
     *
     * @return JSON 文字
     */
    fun toJson(): String = Json.encodeToString(serializer(), this)
}
