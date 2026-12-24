package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.data.LedgerStorageLocation

/**
 * 建立共用物件時由平台決定的設定
 *
 * @property databaseDirectory 共用資料庫所在的目錄
 * @property photosDirectory 訂單照片所在的目錄
 * @property clockEpochMillis 固定的現在時間 (Unix 毫秒)，供測試使用；`null` 時使用系統時間
 */
public data class SharedConfiguration(
    val databaseDirectory: String,
    val photosDirectory: String,
    val clockEpochMillis: Long?,
)

/**
 * 轉成資料層使用的位置
 *
 * @return 只含資料庫與照片目錄的 [LedgerStorageLocation]
 */
internal fun SharedConfiguration.toStorageLocation() = LedgerStorageLocation(databaseDirectory, photosDirectory)
