package com.leoho.buyledger.ui.components

import android.util.Log
import androidx.compose.runtime.Composable
import androidx.compose.ui.platform.LocalUriHandler
import androidx.compose.ui.res.stringResource
import com.leoho.buyledger.R

/** 紀錄的標籤 */
private const val TAG = "PrivacyPolicy"

/**
 * 用瀏覽器開啟隱私權政策的動作，設定頁與同意頁共用；裝置沒有瀏覽器時只留下紀錄
 *
 * @return 使用者點選連結時呼叫，開到 App 語言的段落
 */
@Composable
fun privacyPolicyOpener(): () -> Unit {
    val uriHandler = LocalUriHandler.current
    val address = stringResource(R.string.settings_privacy_policy_url)
    return {
        try {
            uriHandler.openUri(address)
        } catch (exception: IllegalArgumentException) {
            Log.w(TAG, "裝置沒有可以開啟網頁的 App：${exception.javaClass.simpleName}")
        }
    }
}
