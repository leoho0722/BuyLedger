package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.capabilities.NetworkFailure
import kotlinx.serialization.Serializable

/**
 * 案例表的一個回應
 *
 * @property statusCode HTTP 狀態碼
 * @property body 回應內容
 */
@Serializable
internal class ParityHttpResponse(val statusCode: Int, val body: String)

/**
 * 案例表的失敗類別，名稱由 Swift 的 `ParityNetworkFailure` 決定
 *
 * @property kind 類別的名稱
 * @property code 服務回報的錯誤代碼；其他類別為 `null`
 * @property statusCode HTTP 狀態碼；其他類別為 `null`
 */
@Serializable
internal class ParityNetworkFailure private constructor(
    val kind: String,
    val code: String?,
    val statusCode: Int?,
) {

    /** 由共用程式碼的失敗轉換 */
    companion object {

        /**
         * 寫成案例表的欄位
         *
         * @param failure 能力回報的失敗
         * @return 案例表的失敗類別
         */
        fun of(failure: NetworkFailure): ParityNetworkFailure = when (failure) {
            NetworkFailure.Transport -> ParityNetworkFailure("transport", null, null)
            is NetworkFailure.Http -> ParityNetworkFailure("http", null, failure.statusCode)
            NetworkFailure.Decoding -> ParityNetworkFailure("decoding", null, null)
            is NetworkFailure.Api -> ParityNetworkFailure("api", failure.code, null)
            NetworkFailure.QuotaExceeded -> ParityNetworkFailure("quotaExceeded", null, null)
            NetworkFailure.InvalidKey -> ParityNetworkFailure("invalidKey", null, null)
            NetworkFailure.PermissionDenied -> ParityNetworkFailure("permissionDenied", null, null)
            NetworkFailure.AppVerificationFailed -> ParityNetworkFailure("appVerification", null, null)
            NetworkFailure.Unclassified -> ParityNetworkFailure("unclassified", null, null)
        }
    }
}
