package com.leoho.buyledger.platform.backend

import com.google.firebase.appcheck.AppCheckProviderFactory
import com.google.firebase.appcheck.debug.DebugAppCheckProviderFactory

/**
 * Debug 與 `optimized` 以除錯用的 token 驗證，Play Integrity 只認得從 Google Play 安裝的 App
 *
 * 第一次取得 token 時會把這台裝置的除錯 token 寫進 log，登記到 Firebase 主控台之後後端才會接受
 *
 * @return 除錯用的驗證方式
 */
internal fun makeAppCheckProviderFactory(): AppCheckProviderFactory = DebugAppCheckProviderFactory.getInstance()
