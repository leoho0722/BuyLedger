package com.leoho.buyledger.testing

import androidx.compose.material3.DatePickerDefaults
import androidx.compose.material3.ExperimentalMaterial3Api
import androidx.compose.ui.test.hasClickAction
import androidx.compose.ui.test.hasText
import androidx.compose.ui.test.junit4.ComposeTestRule
import androidx.compose.ui.test.performClick
import java.time.LocalDate
import java.time.ZoneOffset
import java.util.Locale
import kotlin.test.assertNotNull

/**
 * 在開著的日期選擇器點選一天，不按完成
 *
 * @receiver 讀取畫面內容的規則
 * @param date 要選的日期，要在選擇器目前顯示的月份
 * @param locale 選擇器使用的語言與地區
 */
@OptIn(ExperimentalMaterial3Api::class)
internal fun ComposeTestRule.clickDay(date: LocalDate, locale: Locale) {
    val dateMillis = date.atStartOfDay(ZoneOffset.UTC).toInstant().toEpochMilli()
    val dayLabel = DatePickerDefaults.dateFormatter().formatDate(dateMillis, locale, forContentDescription = true)
    onNode(hasText(assertNotNull(dayLabel), substring = true) and hasClickAction()).performClick()
}
