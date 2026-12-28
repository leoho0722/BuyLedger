package com.leoho.buyledger.platform

import android.content.Context
import android.os.Build
import androidx.appcompat.app.AppCompatDelegate
import androidx.core.app.LocaleManagerCompat
import java.util.Locale

/**
 * 目前的 App 語言：有個別 App 語言時用它，沒有時用系統語言
 *
 * 裝置的語言清單沒有 App 支援的語言時，結果可能和畫面文字的語言不同；畫面的格式不使用這個函式，改用字串資源的語言
 *
 * 可以從任何執行緒呼叫
 *
 * @param context application context
 * @return 使用者的第一個語言；系統沒有給出語言時是正體中文
 */
fun currentAppLocale(context: Context): Locale {
    // Android 12 沒有個別 App 語言，由 AppCompat 只套用在 Activity，application context 仍是系統語言；
    // Android 13 起由系統套用，這裡不詢問 AppCompat，它每次都要跨行程讀取
    val appCompatLocale = if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
        AppCompatDelegate.getApplicationLocales()[0]
    } else {
        null
    }
    return (appCompatLocale ?: context.resources.configuration.locales[0]).orDefaultLanguage()
}

/**
 * 裝置的第一個系統語言，不受個別 App 語言影響
 *
 * Android 13 起每次都要跨行程讀取，不適合在排序或繪製時逐項呼叫
 *
 * @param context application context
 * @return 使用者的第一個系統語言；系統沒有給出語言時是正體中文
 */
internal fun systemLocale(context: Context): Locale =
    LocaleManagerCompat.getSystemLocales(context)[0].orDefaultLanguage()

/**
 * 沒有語言時改用正體中文，和預設的字串資源相同
 *
 * 裝置的語言都不是 App 支援的語言時，系統給出的語言清單可能是空的，取出的第一個語言是 `null`
 *
 * @receiver 語言清單的第一個語言；清單是空的時候為 `null`
 * @return 原本的語言或正體中文
 */
internal fun Locale?.orDefaultLanguage(): Locale = this ?: Locale.TAIWAN
