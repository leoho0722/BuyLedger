package com.leoho.buyledger.ui.designsystem

import java.time.Instant
import java.time.ZoneId
import java.time.ZoneOffset
import java.time.ZonedDateTime

/**
 * 換成 Material 日期選擇器使用的時間：同一天在 UTC 的零時
 *
 * @param epochMillis 目前的時間
 * @param timeZone 顯示日期的時區
 * @return 日期選擇器的毫秒數
 */
internal fun datePickerMillis(epochMillis: Long, timeZone: ZoneId): Long = zonedDateTime(epochMillis, timeZone)
    .toLocalDate()
    .atStartOfDay(ZoneOffset.UTC)
    .toInstant()
    .toEpochMilli()

/**
 * 換成選擇的日期，時、分、秒與毫秒不變
 *
 * @param epochMillis 目前的時間
 * @param pickedMillis 日期選擇器的毫秒數
 * @param timeZone 顯示日期的時區
 * @return 換了日期的時間；當天沒有這個時刻時順延 (日光節約時間)
 */
internal fun replacingDate(
    epochMillis: Long,
    pickedMillis: Long,
    timeZone: ZoneId,
): Long {
    val pickedDate = zonedDateTime(pickedMillis, ZoneOffset.UTC).toLocalDate()
    return zonedDateTime(epochMillis, timeZone).with(pickedDate).toInstant().toEpochMilli()
}

/**
 * 換成選擇的時與分，日期、秒與毫秒不變
 *
 * @param epochMillis 目前的時間
 * @param hour 選擇的小時，0 到 23
 * @param minute 選擇的分鐘
 * @param timeZone 顯示時間的時區
 * @return 換了時分的時間；當天沒有這個時刻時順延 (日光節約時間)
 */
internal fun replacingTime(
    epochMillis: Long,
    hour: Int,
    minute: Int,
    timeZone: ZoneId,
): Long {
    val current = zonedDateTime(epochMillis, timeZone)
    return current.with(current.toLocalTime().withHour(hour).withMinute(minute)).toInstant().toEpochMilli()
}

/**
 * 一個時刻在指定時區的日期與時間
 *
 * @param epochMillis 時刻
 * @param timeZone 時區
 * @return 日期與時間
 */
internal fun zonedDateTime(epochMillis: Long, timeZone: ZoneId): ZonedDateTime =
    Instant.ofEpochMilli(epochMillis).atZone(timeZone)
