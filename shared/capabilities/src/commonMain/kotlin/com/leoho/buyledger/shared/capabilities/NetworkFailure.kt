package com.leoho.buyledger.shared.capabilities

/** 呼叫遠端服務失敗的類別 */
public sealed interface NetworkFailure {

    /** 連線或傳輸失敗 */
    public data object Transport : NetworkFailure

    /**
     * HTTP 狀態碼不是 2xx
     *
     * @property statusCode 回應的狀態碼
     */
    public data class Http(val statusCode: Int) : NetworkFailure

    /** 回應的內容讀不懂 */
    public data object Decoding : NetworkFailure

    /**
     * 服務回報的業務錯誤
     *
     * @property code 服務的錯誤代碼
     */
    public data class Api(val code: String) : NetworkFailure

    /** 配額用盡 */
    public data object QuotaExceeded : NetworkFailure

    /** 沒有憑證，或憑證無效、過期 */
    public data object InvalidKey : NetworkFailure

    /** 憑證有效，但沒有使用這項服務的權限 */
    public data object PermissionDenied : NetworkFailure

    /** 後端無法確認請求來自沒有被改過的 App */
    public data object AppVerificationFailed : NetworkFailure

    /** 平台的實作丟出約定以外的錯誤 */
    public data object Unclassified : NetworkFailure
}
