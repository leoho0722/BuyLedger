package com.leoho.buyledger.shared.presentation.settings

import com.leoho.buyledger.shared.capabilities.CredentialStorageFailure

/** AI 摘要目前使用誰的金鑰 */
public enum class AIKeySource {

    /** 使用者自己存的金鑰 */
    OWN,

    /** 沒有自填，由 BuyLedger 提供 */
    PROVIDED,
}

/** 對自填金鑰的寫入 */
public enum class AIKeyOperation {

    /** 儲存輸入的金鑰 */
    SAVE,

    /** 清除存過的金鑰 */
    CLEAR,
}

/**
 * 沒有完成的寫入，原本的金鑰仍然有效
 *
 * @property operation 沒有完成的動作
 * @property reason 失敗的原因
 */
public data class AIKeyFailure(val operation: AIKeyOperation, val reason: CredentialStorageFailure)

/**
 * 開啟中的自填金鑰輸入畫面；輸入中的金鑰只留在平台的畫面，不放在這裡
 *
 * @property isConfirmingClear 是否正在確認要不要清除
 * @property operation 進行中的寫入，沒有時為 `null`
 * @property failure 最近一次沒有完成的寫入，沒有時為 `null`
 */
public data class AIKeyEditor(
    val isConfirmingClear: Boolean = false,
    val operation: AIKeyOperation? = null,
    val failure: AIKeyFailure? = null,
) {

    /** 儲存或清除是否正在進行；這段期間不能輸入、送出或關閉畫面 */
    public val isWriting: Boolean
        get() = operation != null
}
