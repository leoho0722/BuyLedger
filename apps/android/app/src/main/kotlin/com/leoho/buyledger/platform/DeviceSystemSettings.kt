package com.leoho.buyledger.platform

import android.content.ActivityNotFoundException
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.provider.Settings
import android.util.Log
import com.leoho.buyledger.shared.capabilities.SystemSettingsOpener

/**
 * 開啟系統設定裡本 App 的頁面，使用者在那裡更改權限
 *
 * @property context application context
 */
class DeviceSystemSettings(private val context: Context) : SystemSettingsOpener {

    /** 開啟設定頁；少數裝置沒有這個頁面，這時只留下紀錄 */
    override fun open() {
        val intent = Intent(
            Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
            Uri.fromParts("package", context.packageName, null),
        ).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        try {
            context.startActivity(intent)
        } catch (error: ActivityNotFoundException) {
            Log.w("SystemSettings", "裝置沒有 App 的設定頁：${error.javaClass.simpleName}")
        }
    }
}
