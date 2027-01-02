package com.leoho.buyledger.shared.parity

import kotlinx.serialization.json.JsonArray
import kotlinx.serialization.json.JsonElement
import kotlinx.serialization.json.JsonObject
import kotlinx.serialization.json.JsonPrimitive
import kotlinx.serialization.json.doubleOrNull
import kotlinx.serialization.json.longOrNull
import kotlin.math.abs
import kotlin.math.max

/** 顯示用比例的容許誤差；兩個平台把十進位轉成浮點數時，最後一位可能不同 */
private const val RELATIVE_TOLERANCE = 1e-12

/**
 * 找出計算結果和對照檔第一個不同的欄位
 *
 * @param expected 對照檔中的值
 * @param actual 計算結果中的值
 * @param path [expected] 在整份結果中的位置
 * @return 第一個不同之處的說明，含欄位路徑，值不同時也列出兩邊的值；沒有不同時為 `null`，非整數的數字在相對誤差內視為相同
 */
internal fun firstDifference(
    expected: JsonElement,
    actual: JsonElement,
    path: String = "",
): String? = when {
    expected is JsonObject && actual is JsonObject ->
        (expected.keys + actual.keys).firstNotNullOfOrNull { key ->
            val keyPath = if (path.isEmpty()) key else "$path.$key"
            val expectedValue = expected[key] ?: return@firstNotNullOfOrNull "$keyPath 不在對照檔"
            val actualValue = actual[key] ?: return@firstNotNullOfOrNull "$keyPath 不在計算結果"
            firstDifference(expectedValue, actualValue, keyPath)
        }

    expected is JsonArray && actual is JsonArray ->
        expected.zip(actual).withIndex().firstNotNullOfOrNull { (index, pair) ->
            firstDifference(pair.first, pair.second, "$path[$index]")
        } ?: "$path 的對照檔有 ${expected.size} 項，計算結果有 ${actual.size} 項".takeIf { expected.size != actual.size }

    expected is JsonPrimitive && actual is JsonPrimitive && isSame(expected, actual) -> null

    else -> "$path 的對照檔是 $expected，計算結果是 $actual"
}

/**
 * 字串、布林與 `null` 要完全相同；整數完全相同，其他數字比相對誤差
 *
 * @param expected 對照檔中的基本值
 * @param actual 計算結果中的基本值
 * @return 依上述規則視為相同時為 `true`
 */
private fun isSame(expected: JsonPrimitive, actual: JsonPrimitive): Boolean {
    if (expected.isString || actual.isString) return expected == actual

    val expectedInteger = expected.longOrNull
    val actualInteger = actual.longOrNull
    if (expectedInteger != null && actualInteger != null) return expectedInteger == actualInteger

    val expectedNumber = expected.doubleOrNull ?: return expected == actual
    val actualNumber = actual.doubleOrNull ?: return false
    return abs(expectedNumber - actualNumber) <= RELATIVE_TOLERANCE * max(abs(expectedNumber), abs(actualNumber))
}
