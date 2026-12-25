package com.leoho.buyledger.shared.presentation.campaigns

import kotlinx.datetime.LocalDate

/**
 * 記住最後一次評估自動停止收單是哪一天，同一個本地日只評估一次
 *
 * 整個 App 共用一個實例，清單的 Store 重新建立時也不會重複評估；只在主執行緒使用
 */
public class CampaignAutoCloseSchedule {

    /** 最後一次評估的本地日期；還沒評估過時為 `null` */
    private var lastDay: LocalDate? = null

    /**
     * 取得某一天的評估權
     *
     * @param day 本地日期
     * @return 上一次評估的不是這一天時為 `true`
     */
    internal fun claim(day: LocalDate): Boolean {
        if (day == lastDay) return false
        lastDay = day
        return true
    }
}
