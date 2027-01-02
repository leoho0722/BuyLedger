package com.leoho.buyledger.shared.coremodel

import kotlin.time.Instant

/**
 * 開團在系統行事曆的提醒
 *
 * @property campaignId 開團的識別碼
 * @property eventIdentifier 行事曆事件的識別碼
 * @property reminderTimestamp 提醒的時間
 */
public data class CampaignReminderLink(
    val campaignId: String,
    val eventIdentifier: String,
    val reminderTimestamp: Instant,
)
