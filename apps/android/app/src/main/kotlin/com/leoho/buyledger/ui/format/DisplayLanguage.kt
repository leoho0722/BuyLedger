package com.leoho.buyledger.ui.format

import java.util.Locale

/**
 * 格式採用的語言，和字串資源相同才不會在同一個畫面混用：`values-en/` 是英文，其他語言都使用正體中文的 `values/`
 *
 * @property nameLocale 月份與星期名稱採用的語系
 */
internal enum class DisplayLanguage(val nameLocale: Locale) {

    /** 正體中文 */
    TRADITIONAL_CHINESE(Locale.TAIWAN),

    /** 英文 */
    ENGLISH(Locale.US),
    ;

    /** 由語言標籤決定顯示語言 */
    companion object {

        /**
         * 判斷畫面的語言
         *
         * @param locale 畫面使用的語言，可以是裝置上的任何語言
         * @return 對應的格式語言
         */
        fun of(locale: Locale): DisplayLanguage =
            if (locale.language == Locale.ENGLISH.language) ENGLISH else TRADITIONAL_CHINESE
    }
}
