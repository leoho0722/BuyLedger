package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.coremodel.Campaign
import com.leoho.buyledger.shared.coremodel.CampaignReminderLink
import com.leoho.buyledger.shared.coremodel.CampaignStatus
import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import com.leoho.buyledger.shared.coremodel.nameKey
import com.leoho.buyledger.shared.coremodel.trimmedWhitespace
import kotlinx.datetime.LocalDateTime
import kotlinx.datetime.LocalTime
import kotlinx.datetime.TransitionHandler
import kotlinx.datetime.toInstant
import kotlin.time.Instant

/**
 * 開團表單正在輸入的內容
 *
 * @property name 開團名稱，可能含頭尾空白
 * @property openDateEpochMillis 開團日期 (Unix 毫秒)
 * @property closeDateEpochMillis 結單日期 (Unix 毫秒)
 * @property status 是否仍在收單
 * @property notes 備註
 * @property wantsReminder 是否要在系統行事曆加訂購提醒
 * @property reminderEpochMillis 提醒的時間 (Unix 毫秒)
 */
public data class CampaignDraft(
    val name: String,
    val openDateEpochMillis: Long,
    val closeDateEpochMillis: Long,
    val status: CampaignStatus,
    val notes: String,
    val wantsReminder: Boolean,
    val reminderEpochMillis: Long,
)

/** 提醒時間預設是當天上午 9 點 */
private const val DEFAULT_REMINDER_HOUR = 9

/**
 * 表單開啟時的內容
 *
 * @param campaign 要編輯的開團；新增時為 `null`
 * @param link 這個開團的提醒；沒有時為 `null`
 * @param now 現在時間，新增的開團日期與沒有結單日時的預設值
 * @param calendar 決定提醒預設時間的日曆；曆法設定無效時為 `null`
 * @return 結單日與提醒時間一定有值的內容
 */
internal fun campaignDraft(
    campaign: Campaign?,
    link: CampaignReminderLink?,
    now: Instant,
    calendar: LedgerCalendar?,
): CampaignDraft {
    val closeDate = campaign?.closeDate ?: now
    val reminderTime = link?.reminderTimestamp
        ?: calendar?.let {
            LocalDateTime(it.localDate(closeDate), LocalTime(DEFAULT_REMINDER_HOUR, 0))
                .toInstant(it.timeZone, TransitionHandler.USE_OFFSET_BEFORE)
        }
        ?: closeDate
    return CampaignDraft(
        name = campaign?.name ?: "",
        openDateEpochMillis = (campaign?.openDate ?: now).toEpochMilliseconds(),
        closeDateEpochMillis = closeDate.toEpochMilliseconds(),
        status = campaign?.status ?: CampaignStatus.ONGOING,
        notes = campaign?.notes ?: "",
        wantsReminder = link != null,
        reminderEpochMillis = reminderTime.toEpochMilliseconds(),
    )
}

/**
 * 要寫入的開團，名稱與備註去掉頭尾空白
 *
 * @param id 開團的識別碼
 * @param base 編輯前的開團，沿用它的結團日期；新增時為 `null`
 * @return 依表單內容建立的 [Campaign]
 */
internal fun CampaignDraft.toCampaign(id: String, base: Campaign?): Campaign = Campaign(
    id = id,
    name = name.trimmedWhitespace(),
    openDate = Instant.fromEpochMilliseconds(openDateEpochMillis),
    closeDate = Instant.fromEpochMilliseconds(closeDateEpochMillis),
    status = status,
    settledDate = base?.settledDate,
    notes = notes.trimmedWhitespace(),
)

/**
 * 比較用的內容，文字以正規化形式比對，和平台的字串比較一致
 *
 * @return 名稱與備註換成 [nameKey] 的內容
 */
internal fun CampaignDraft.comparable(): CampaignDraft = copy(name = nameKey(name), notes = nameKey(notes))
