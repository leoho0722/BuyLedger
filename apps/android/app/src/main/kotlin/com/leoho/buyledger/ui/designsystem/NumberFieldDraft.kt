package com.leoho.buyledger.ui.designsystem

import com.leoho.buyledger.ui.format.formatNumber

/** 可以輸入的數字：正負號、整數與小數點，不接受科學記號 */
private val plainNumber = Regex("""-?(?:[0-9]+\.?[0-9]*|\.[0-9]+)""")

/** 每三位有一個逗號的數字，例如「1,234.5」 */
private val groupedNumber = Regex("""-?[0-9]{1,3}(?:,[0-9]{3})+(?:\.[0-9]*)?""")

/**
 * 數字欄位輸入中的文字，規則和 iOS 相同
 *
 * 取得焦點時清空，離開時依格式顯示目前的值；只有使用者輸入才會送出新的值，全部刪除時還原取得焦點時的值
 *
 * @param initialValue 正規化的十進位字串
 * @param fractionDigits 顯示的小數位數，由最少到最多
 */
class NumberFieldDraft(initialValue: String, fractionDigits: IntRange) {

    /** 顯示的小數位數 */
    private var fractionDigits = fractionDigits

    /** 送出與讀回的值 */
    private var sentValues = SentValues(initialValue, ::isSameNumber)

    /** 這次取得焦點時的值，全部刪除時用來還原 */
    private var focusedValue = initialValue

    /** 這次取得焦點後是否送出過 */
    private var hasSentValue = false

    /** 欄位顯示的文字；輸入中是使用者的原文 */
    var text: String = displayText()
        private set

    /** 是否正在輸入 */
    var isFocused: Boolean = false
        private set

    /** 取得焦點並清空；已經有焦點時不再清空 */
    fun focus() {
        if (isFocused) return
        isFocused = true
        hasSentValue = false
        focusedValue = sentValues.lastReadValue
        text = ""
    }

    /** 失去焦點，改為依格式顯示目前的值 */
    fun blur() {
        isFocused = false
        hasSentValue = false
        text = displayText()
    }

    /**
     * 使用者改了文字；看不懂的文字保留在欄位裡，但是不送出
     *
     * @param text 改完後的整段文字
     * @return 要送出的正規化數值；不必送出時是 `null`
     */
    fun edit(text: String): String? {
        if (text == this.text) return null
        this.text = text
        val value = if (text.isEmpty()) focusedValue.takeIf { hasSentValue } else parsedNumber(text)
        if (value != null) {
            hasSentValue = true
            sentValues.send(value)
        }
        return value
    }

    /**
     * 欄位的值改變；輸入中只有其他地方改變的值會取代文字
     *
     * @param value 正規化的十進位字串
     */
    fun valueChanged(value: String) {
        val result = sentValues.receive(value)
        val replacesText = when (result) {
            ReadBackResult.UNCHANGED -> false
            ReadBackResult.SENT, ReadBackResult.ADJUSTED -> !isFocused
            ReadBackResult.EXTERNAL -> true
        }
        if (replacesText) text = displayText()
    }

    /**
     * 小數位數改變，例如換了幣別；輸入中不改變文字
     *
     * @param fractionDigits 新的小數位數
     */
    internal fun fractionDigitsChanged(fractionDigits: IntRange) {
        if (fractionDigits == this.fractionDigits) return
        this.fractionDigits = fractionDigits
        if (!isFocused) text = displayText()
    }

    /**
     * 保存輸入中的內容
     *
     * @return 可以交給 [restore] 的內容
     */
    internal fun snapshot(): Snapshot = Snapshot(sentValues.lastReadValue, focusedValue, hasSentValue, text)

    /**
     * 還原成輸入中的樣子
     *
     * @param snapshot [snapshot] 保存的內容
     */
    internal fun restore(snapshot: Snapshot) {
        sentValues = SentValues(snapshot.value, ::isSameNumber)
        focusedValue = snapshot.focusedValue
        hasSentValue = snapshot.hasSentValue
        text = snapshot.text
        isFocused = true
    }

    /**
     * 依格式顯示目前的值
     *
     * @return 不加千分位的數字；讀不懂時是「—」
     */
    private fun displayText(): String = formatNumber(sentValues.lastReadValue, fractionDigits, isGrouped = false)

    /**
     * 輸入中的內容
     *
     * @property value 最後讀到的值
     * @property focusedValue 取得焦點時的值
     * @property hasSentValue 取得焦點後是否送出過
     * @property text 使用者的原文
     */
    internal data class Snapshot(
        val value: String,
        val focusedValue: String,
        val hasSentValue: Boolean,
        val text: String,
    )
}

/**
 * 解析使用者輸入的數字
 *
 * 部分語言的數字鍵盤只有逗號，所以不是千分位的單一逗號視為小數點
 *
 * @param text 使用者的原文
 * @return 正規化的十進位字串；看不懂時是 `null`
 */
private fun parsedNumber(text: String): String? {
    val trimmed = text.trim()
    val number = when {
        groupedNumber.matches(trimmed) -> trimmed.replace(",", "")
        '.' !in trimmed && trimmed.count { it == ',' } == 1 -> trimmed.replace(',', '.')
        else -> trimmed
    }
    if (!plainNumber.matches(number)) return null
    return number.toBigDecimal().stripTrailingZeros().toPlainString()
}

/**
 * 兩個字串是不是同一個數字，位數不同也算相同
 *
 * @param first 第一個字串
 * @param second 第二個字串
 * @return 數值相同，或看不懂但文字相同
 */
private fun isSameNumber(first: String, second: String): Boolean {
    if (first == second) return true
    val firstNumber = first.toBigDecimalOrNull() ?: return false
    val secondNumber = second.toBigDecimalOrNull() ?: return false
    return firstNumber.compareTo(secondNumber) == 0
}
