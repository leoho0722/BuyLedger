package com.leoho.buyledger.shared.capabilities

/**
 * 金鑰等機密文字；印出時遮蔽內容，只有 [reveal] 取得原文
 *
 * @property value 原文
 */
public class SecretText(private val value: String) {

    /**
     * 取得原文，只在組請求與寫進安全儲存時使用
     *
     * @return 原文
     */
    public fun reveal(): String = value

    /**
     * 比較兩段機密文字
     *
     * @param other 要比較的物件
     * @return [other] 是原文相同的 [SecretText] 時為 `true`
     */
    override fun equals(other: Any?): Boolean = other is SecretText && other.value == value

    /**
     * 計算雜湊值
     *
     * @return 由原文算出的雜湊值
     */
    override fun hashCode(): Int = value.hashCode()

    /**
     * 轉成可以寫進紀錄與測試訊息的字串
     *
     * @return 固定的遮蔽字串，長度和內容都與原文無關
     */
    override fun toString(): String = "SecretText(***)"
}
