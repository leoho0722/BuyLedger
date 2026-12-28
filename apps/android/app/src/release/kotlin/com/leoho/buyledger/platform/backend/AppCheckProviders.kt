package com.leoho.buyledger.platform.backend

import com.google.firebase.appcheck.AppCheckProviderFactory
import com.google.firebase.appcheck.playintegrity.PlayIntegrityAppCheckProviderFactory

/**
 * 上架的建置以 Play Integrity 驗證
 *
 * @return Play Integrity 的驗證方式
 */
internal fun makeAppCheckProviderFactory(): AppCheckProviderFactory =
    PlayIntegrityAppCheckProviderFactory.getInstance()
