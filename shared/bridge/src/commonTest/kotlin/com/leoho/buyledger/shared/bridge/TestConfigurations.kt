package com.leoho.buyledger.shared.bridge

/** 不會開啟資料庫的測試使用的設定；目錄不存在 */
internal fun makeConfiguration(clockEpochMillis: Long? = null) = SharedConfiguration(
    databaseDirectory = "/nonexistent/ledger",
    photosDirectory = "/nonexistent/ledger/photos",
    clockEpochMillis = clockEpochMillis,
)
