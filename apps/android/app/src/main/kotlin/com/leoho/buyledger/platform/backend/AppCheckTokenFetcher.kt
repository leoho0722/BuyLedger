package com.leoho.buyledger.platform.backend

import android.content.Context
import com.google.firebase.FirebaseApp
import com.google.firebase.FirebaseOptions
import com.google.firebase.appcheck.FirebaseAppCheck
import kotlinx.coroutines.CoroutineDispatcher
import kotlinx.coroutines.tasks.await
import kotlinx.coroutines.withContext

/** App Check 專用的 FirebaseApp；開發用的 debug token 依這個名稱登記，改名後要重新登記 */
internal const val APP_CHECK_APP_NAME = "app-check"

/** 向 App Check 要求 token；失敗時丟出它的例外 */
internal interface AppCheckTokenFetcher {

    /**
     * 取得可以重複使用的 token
     *
     * @param isRenewed 為 `true` 時換新，不使用保存的那一個
     * @return token
     */
    suspend fun fetchReusable(isRenewed: Boolean): String

    /**
     * 取得有效時間較短、每次都是新的 token
     *
     * @return token
     */
    suspend fun fetchLimitedUse(): String
}

/**
 * 以 Firebase 的 App Check 取得 token
 *
 * 第一次需要 token 時才初始化 Firebase，沒有使用需要後端的功能時不會向它送出請求
 *
 * @property context application context
 * @property settings Firebase 專案的設定，每一項都要有內容
 * @property ioDispatcher 初始化時讀取檔案的派送器
 */
internal class FirebaseAppCheckTokenFetcher(
    private val context: Context,
    private val settings: FirebaseSettings,
    private val ioDispatcher: CoroutineDispatcher,
) : AppCheckTokenFetcher {

    /** 已經裝好驗證方式的 App Check；關閉自動更新，只在送出請求時取得 token */
    private val appCheck: FirebaseAppCheck by lazy { makeAppCheck(context, settings) }

    /**
     * 向 Firebase 取得可以重複使用的 token
     *
     * @param isRenewed 為 `true` 時換新，不使用保存的那一個
     * @return token
     * @throws Exception 初始化或取得失敗時，由 Firebase 丟出
     */
    override suspend fun fetchReusable(isRenewed: Boolean): String =
        initializedAppCheck().getAppCheckToken(isRenewed).await().token

    /**
     * 向 Firebase 取得有效時間較短、每次都是新的 token
     *
     * @return token
     * @throws Exception 初始化或取得失敗時，由 Firebase 丟出
     */
    override suspend fun fetchLimitedUse(): String = initializedAppCheck().limitedUseAppCheckToken.await().token

    /**
     * 初始化會讀取檔案，所以在背景執行
     *
     * @return 可以要求 token 的 App Check
     */
    private suspend fun initializedAppCheck(): FirebaseAppCheck = withContext(ioDispatcher) { appCheck }
}

/**
 * 建立 App Check 與它專用的 FirebaseApp，還不會送出請求
 *
 * 不使用預設的 FirebaseApp：建立它就會啟動當機與執行速度的紀錄，要等使用者同意
 *
 * @param context application context
 * @param settings Firebase 專案的設定，每一項都要有內容
 * @return 已經裝好驗證方式的 App Check
 */
internal fun makeAppCheck(context: Context, settings: FirebaseSettings): FirebaseAppCheck {
    val app = FirebaseApp.initializeApp(context, settings.toFirebaseOptions(), APP_CHECK_APP_NAME)
    return FirebaseAppCheck.getInstance(app).apply {
        installAppCheckProviderFactory(makeAppCheckProviderFactory(), false)
    }
}

/**
 * 轉成建立 FirebaseApp 的參數
 *
 * @return 每一項都有內容時才能使用的參數
 */
internal fun FirebaseSettings.toFirebaseOptions(): FirebaseOptions = FirebaseOptions
    .Builder()
    .setProjectId(projectId)
    .setGcmSenderId(projectNumber)
    .setApplicationId(appId)
    .setApiKey(apiKey)
    .build()
