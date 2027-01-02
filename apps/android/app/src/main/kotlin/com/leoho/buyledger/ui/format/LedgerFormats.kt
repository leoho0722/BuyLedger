package com.leoho.buyledger.ui.format

import androidx.compose.runtime.Composable
import androidx.compose.runtime.ReadOnlyComposable
import androidx.compose.ui.res.stringResource
import com.leoho.buyledger.R
import java.util.Locale

/** 沒有資料或讀不懂時顯示的符號，兩種語言相同 */
const val UNAVAILABLE_TEXT = "—"

/** 畫面使用的語言，由系統選用的字串資源決定，格式才會和文字是同一種語言；語言改變時重組 */
val currentLocale: Locale
    @Composable @ReadOnlyComposable
    get() = Locale.forLanguageTag(stringResource(R.string.app_language_tag))
