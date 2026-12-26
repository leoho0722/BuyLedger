package com.leoho.buyledger.shared.presentation.orderedit

/**
 * 訂單表單的草稿：使用者的輸入與基底，可以轉成字串保存
 *
 * 由 [OrderEditState.draft] 取得，以 [decodeOrderDraft] 讀回之後用 [OrderEditSeed.Restored] 開啟
 *
 * @property session 草稿保存的內容
 */
@ConsistentCopyVisibility
public data class OrderDraft internal constructor(internal val session: OrderEditSession) {

    /**
     * 轉成可以保存的字串
     *
     * @return 帶格式版本的 JSON
     */
    public fun encoded(): String = encodeOrderDraft(session)
}

/** 讀回草稿的結果 */
public sealed interface OrderDraftDecoding {

    /**
     * 讀回成功
     *
     * @property draft 讀回的草稿
     */
    public data class Decoded(val draft: OrderDraft) : OrderDraftDecoding

    /** 格式版本不是這一版 App 認得的版本 */
    public data object UnsupportedVersion : OrderDraftDecoding

    /** 不是草稿、缺少欄位，或有不認得的值 */
    public data object Unreadable : OrderDraftDecoding
}
