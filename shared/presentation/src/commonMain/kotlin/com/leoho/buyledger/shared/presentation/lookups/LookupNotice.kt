package com.leoho.buyledger.shared.presentation.lookups

/** 主檔管理畫面沒有表單可以顯示原因的失敗；類別與對帳狀態不用讀取就能開啟編輯表單，只會有 [DELETE_FAILED] */
public enum class LookupNotice {

    /** 刪除失敗，項目還在 */
    DELETE_FAILED,

    /** 讀不到編輯需要的主檔，編輯表單沒有開啟 */
    OPEN_FAILED,

    /** 要編輯的項目已經在別處刪除或改名，編輯表單沒有開啟 */
    REMOVED_ELSEWHERE,
}
