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

    /** 沒有金鑰或金鑰無效 */
    public data object InvalidKey : NetworkFailure
}

/** 平台實作丟出沒有分類的錯誤時使用的類別 */
internal val unclassifiedNetworkFailure: NetworkFailure = NetworkFailure.Api(code = "unknown")
