package com.leoho.buyledger.ui.designsystem

/** 欄位讀到的值和之前相比的結果 */
internal enum class ReadBackResult {

    /** 和上次讀到的相同 */
    UNCHANGED,

    /** 讀回使用者輸入的值 */
    SENT,

    /** 送出後讀回不同的值，例如超過上限而被調整 */
    ADJUSTED,

    /** 沒有輸入時，值由其他地方改變 */
    EXTERNAL,
}

/**
 * 分辨欄位讀到的值是自己送出的，還是由其他地方改變的
 *
 * 送出的值要等下一次更新畫面才讀得到，這時使用者可能又輸入了幾個字；讀到較早送出的值時不能蓋掉輸入中的文字
 *
 * @param T 值的型別
 * @param initialValue 建立欄位時的值
 * @property isSame 判斷兩個值是否相同
 */
internal class SentValues<T>(initialValue: T, private val isSame: (T, T) -> Boolean = { a, b -> a == b }) {

    /** 最後讀到的值 */
    var lastReadValue: T = initialValue
        private set

    /** 已經送出、還沒讀回的值，由舊到新 */
    private val pendingValues = ArrayDeque<T>()

    /**
     * 記住送出的值
     *
     * @param value 使用者輸入的值
     */
    fun send(value: T) {
        pendingValues.addLast(value)
    }

    /**
     * 比對讀到的值
     *
     * @param value 目前的值
     * @return 值的來源
     */
    fun receive(value: T): ReadBackResult {
        val sentIndex = pendingValues.indexOfLast { isSame(it, value) }
        if (isSame(value, lastReadValue)) {
            // 輸入後又改回原本的值，不會再讀到中間的值
            if (sentIndex >= 0 && sentIndex == pendingValues.lastIndex) pendingValues.clear()
            return ReadBackResult.UNCHANGED
        }

        lastReadValue = value
        if (sentIndex >= 0) {
            repeat(sentIndex + 1) { pendingValues.removeFirst() }
            return ReadBackResult.SENT
        }
        if (pendingValues.isEmpty()) return ReadBackResult.EXTERNAL
        pendingValues.clear()
        return ReadBackResult.ADJUSTED
    }
}
