package com.leoho.buyledger.shared.capabilities

/** 裝置上舊版資料的狀態 */
public enum class LegacyDataState {

    /** 沒有舊版資料，也沒有資料遷移；畫面不提供資料遷移的入口 */
    ABSENT,

    /** 舊版資料還沒匯入共用資料庫 */
    PENDING_IMPORT,

    /** 舊版資料已經匯入共用資料庫 */
    IMPORTED,
}
