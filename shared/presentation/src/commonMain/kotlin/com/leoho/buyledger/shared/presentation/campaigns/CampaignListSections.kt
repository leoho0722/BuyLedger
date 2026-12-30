package com.leoho.buyledger.shared.presentation.campaigns

import com.leoho.buyledger.shared.coremodel.CampaignStatus

/** 開團清單依開團日期分組的單位 */
public enum class CampaignGrouping {

    /** 依日 */
    DAY,

    /** 依月，區段內再分日 */
    MONTH,

    /** 依年，區段內再分月 */
    YEAR,
}

/** 區段標題要用的日期格式，文字由平台產生 */
public enum class CampaignSectionTitleKind {

    /** 一天，平台依和今天的差距顯示今天、昨天或月日與星期 */
    DAY,

    /** 年與月 */
    YEAR_MONTH,

    /** 年 */
    YEAR,

    /** 月 */
    MONTH,
}

/**
 * 區段或子群組的標題
 *
 * @property kind 要用的日期格式
 * @property dateEpochMillis 區段第一天在計算時區的零點 (Unix 毫秒)
 */
public data class CampaignSectionTitle(val kind: CampaignSectionTitleKind, val dateEpochMillis: Long)

/**
 * 開團清單的一個區段
 *
 * @property title 區段標題
 * @property subgroups 由新到舊的子群組；依日分組時只有一個沒有標題的子群組
 */
public data class CampaignSection(val title: CampaignSectionTitle, val subgroups: List<CampaignSubgroup>)

/**
 * 區段內的子群組
 *
 * @property title 子群組標題；依日分組時為 `null`
 * @property campaigns 依開團日期由新到舊，日期相同時依名稱
 */
public data class CampaignSubgroup(val title: CampaignSectionTitle?, val campaigns: List<CampaignListItem>)

/**
 * 清單上的一個開團
 *
 * @property id 開團的識別碼
 * @property name 開團名稱
 * @property status 是否仍在收單
 * @property isSettled 是否已結團
 * @property openDateEpochMillis 開團日期 (Unix 毫秒)
 * @property figures 它的訂單彙總；從來沒有讀到訂單，或讀到訂單之後才建立時為 `null`
 */
public data class CampaignListItem(
    val id: String,
    val name: String,
    val status: CampaignStatus,
    val isSettled: Boolean,
    val openDateEpochMillis: Long,
    val figures: CampaignListFigures?,
)

/**
 * 清單上一個開團的訂單彙總
 *
 * @property orderCount 訂單筆數
 * @property receivables 應收金額，正規化十進位字串，新台幣
 * @property receivedAmount 已收金額，正規化十進位字串，新台幣
 * @property receivedRatio 已收比例，只用於進度條
 * @property arrivedCount 已到貨的訂單筆數
 * @property expectedArrivalCount 未取消也未合併的訂單筆數
 * @property arrivalRatio 到貨比例，只用於進度條
 */
public data class CampaignListFigures(
    val orderCount: Int,
    val receivables: String,
    val receivedAmount: String,
    val receivedRatio: Double,
    val arrivedCount: Int,
    val expectedArrivalCount: Int,
    val arrivalRatio: Double,
)
