package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.capabilities.LedgerCalendarSource
import com.leoho.buyledger.shared.coremodel.LedgerCalendar
import com.leoho.buyledger.shared.data.CampaignEdits
import com.leoho.buyledger.shared.data.PersistenceResult
import com.leoho.buyledger.shared.domain.evaluatingAutoClose
import com.leoho.buyledger.shared.presentation.CommitResult
import com.leoho.buyledger.shared.presentation.faultCode
import kotlin.time.Clock

/**
 * 把結單日已過的收單中開團改為已停止收單
 *
 * @property edits 開團的讀取與寫入
 * @property schedule 同一個本地日只評估一次
 * @property clock 現在時間的來源
 * @property calendarSource 裝置曆法設定的來源
 */
internal class CampaignAutoCloser(
    private val edits: CampaignEdits,
    private val schedule: CampaignAutoCloseSchedule,
    private val clock: Clock,
    private val calendarSource: LedgerCalendarSource,
) {

    /**
     * 今天還沒評估過時，以目前的開團逐一寫入要停止收單的開團
     *
     * 別處已經改過的開團略過；寫入失敗時停止，當天不再重試。曆法設定無效時不評估
     *
     * @return 寫入的結果
     */
    suspend fun closeOverdue(): CommitResult<CampaignListIntent> {
        val settings = calendarSource.current()
        val calendar = LedgerCalendar.from(settings.timeZoneId, settings.firstWeekday)
            ?: return CommitResult.Completed(AutoCloseFinished)
        val now = clock.now()
        val campaigns = when (val read = edits.fetchCurrentCampaigns()) {
            is PersistenceResult.Failure -> return CommitResult.Failed(AutoCloseFailed, read.failure.faultCode)
            is PersistenceResult.Success -> read.value
        }
        // 讀取成功後才記下這一天，讀取失敗時下一次事件還會評估
        if (!schedule.claim(calendar.localDate(now))) return CommitResult.Completed(AutoCloseFinished)

        for (campaign in campaigns) {
            val evaluated = campaign.evaluatingAutoClose(now, calendar)
            if (evaluated.status == campaign.status) continue
            val result = edits.saveCampaign(evaluated, base = campaign)
            if (result is PersistenceResult.Failure) {
                return CommitResult.Failed(AutoCloseFailed, result.failure.faultCode)
            }
        }
        return CommitResult.Completed(AutoCloseFinished)
    }
}
