package com.leoho.buyledger.shared.coremodel

import kotlin.time.Instant

/**
 * 一次團購批次
 *
 * @property id 開團的識別碼
 * @property name 開團名稱，也是訂單歸屬的依據
 * @property openDate 開團日期
 * @property closeDate 結單日期；`null` 表示持續收單
 * @property status 是否仍在收單
 * @property settledDate 結團日期；`null` 表示尚未結團
 * @property notes 備註；沒有時為空字串
 */
public data class Campaign(
    val id: String,
    val name: String,
    val openDate: Instant,
    val closeDate: Instant?,
    val status: CampaignStatus,
    val settledDate: Instant?,
    val notes: String,
)
