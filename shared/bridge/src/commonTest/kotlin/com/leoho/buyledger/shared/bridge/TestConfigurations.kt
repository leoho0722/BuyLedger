package com.leoho.buyledger.shared.bridge

/**
 * 不會開啟資料庫的測試使用的設定
 *
 * @param clockEpochMillis 固定的現在時間 (Unix 毫秒)；`null` 時使用系統時間
 * @return 資料庫與照片目錄都不存在的設定
 */
internal fun makeConfiguration(clockEpochMillis: Long? = null) = SharedConfiguration(
    databaseDirectory = "/nonexistent/ledger",
    photosDirectory = "/nonexistent/ledger/photos",
    clockEpochMillis = clockEpochMillis,
    allowsCustomAiModels = false,
)
