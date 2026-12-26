package com.leoho.buyledger.shared.presentation.lookups

/** 主檔表單沒有存成功、而且和業務規則無關的原因；表單保持開啟並保留輸入 */
public enum class LookupFormProblem {

    /** 寫入失敗，可以再試一次 */
    SAVE_FAILED,

    /** 項目已經在別處更新；要載入最新內容才能繼續編輯，或關閉表單 */
    CHANGED_ELSEWHERE,

    /** 項目已經在別處刪除，只能關閉表單 */
    REMOVED_ELSEWHERE,

    /** 項目已經在別處更新，而且最新內容載入失敗；可以再載入一次，或關閉表單 */
    RELOAD_FAILED,
}
