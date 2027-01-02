package com.leoho.buyledger.shared.presentation.session

/** 一步規則要 reducer 接著啟動的工作 */
internal sealed interface SessionAction {

    /** 要求一次解鎖驗證 */
    data object Authenticate : SessionAction

    /**
     * 執行一個啟動處置
     *
     * @property code 處置代碼
     * @property explanation 使用者做選擇時的原因說明字串
     */
    data class Resolve(val code: String, val explanation: String) : SessionAction
}

/**
 * 一步規則的結果
 *
 * @property state 新的狀態
 * @property action 要啟動的工作；沒有時為 `null`
 */
internal data class SessionStep(val state: AppSessionState, val action: SessionAction? = null)
