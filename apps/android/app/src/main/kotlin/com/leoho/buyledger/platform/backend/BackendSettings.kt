package com.leoho.buyledger.platform.backend

import com.leoho.buyledger.BuildConfig

/**
 * 連線到 BuyLedger 後端與 Firebase 需要的設定；不是機密
 *
 * @property host 後端的主機名稱；空的時候不送出請求
 * @property firebase 取得 App Check token 與收集紀錄使用的 Firebase 專案
 * @property collectsTelemetry 使用者同意後是否收集使用情形、當機與執行速度的紀錄；只有 release 收集
 */
data class BackendSettings(
    val host: String,
    val firebase: FirebaseSettings,
    val collectsTelemetry: Boolean,
) {

    /** 建立設定 */
    companion object {

        /**
         * 這次建置的設定
         *
         * @return 建置時沒有提供的項目是空字串
         */
        fun fromBuild(): BackendSettings = BackendSettings(
            host = BuildConfig.BACKEND_HOST,
            firebase = FirebaseSettings(
                projectId = BuildConfig.FIREBASE_PROJECT_ID,
                projectNumber = BuildConfig.FIREBASE_PROJECT_NUMBER,
                appId = BuildConfig.FIREBASE_APP_ID,
                apiKey = BuildConfig.FIREBASE_API_KEY,
            ),
            collectsTelemetry = BuildConfig.BUILD_TYPE == "release",
        )
    }
}

/**
 * 辨識 Firebase 專案的設定
 *
 * @property projectId 專案 ID
 * @property projectNumber 專案編號，Play Integrity 需要
 * @property appId Android App 的 App ID
 * @property apiKey API key
 */
data class FirebaseSettings(
    val projectId: String,
    val projectNumber: String,
    val appId: String,
    val apiKey: String,
) {

    /** 每一項都有設定；少一項就不能初始化 */
    val isComplete: Boolean
        get() = listOf(projectId, projectNumber, appId, apiKey).none { it.isBlank() }
}
