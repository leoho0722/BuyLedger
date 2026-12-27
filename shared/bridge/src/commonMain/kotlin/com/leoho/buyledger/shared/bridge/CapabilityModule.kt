package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.capabilities.AiCredentialResolver
import com.leoho.buyledger.shared.capabilities.AiModelMenuRepository
import com.leoho.buyledger.shared.capabilities.AiModelSelection
import com.leoho.buyledger.shared.capabilities.AppEnvironmentEventBus
import com.leoho.buyledger.shared.capabilities.IssuedAiCredentialSource
import com.leoho.buyledger.shared.capabilities.PreferencesRepository
import org.koin.core.module.Module
import org.koin.dsl.module

/**
 * 建在平台能力之上的共用物件；平台的模組註冊了每一個能力之後才能加入
 *
 * 偏好設定與環境事件在建立容器時就建立：偏好設定要在第一個畫面之前讀好，事件要從那時開始收
 *
 * @param configuration 由平台決定的設定
 * @return 註冊 [PreferencesRepository]、[AppEnvironmentEventBus]、[IssuedAiCredentialSource]、
 *   [AiCredentialResolver]、[AiModelMenuRepository] 與 [AiModelSelection] 單例的模組
 */
internal fun capabilityModule(configuration: SharedConfiguration): Module = module {
    single(createdAtStart = true) { PreferencesRepository(storage = get(), scope = get(environmentScope)) }
    single(createdAtStart = true) { AppEnvironmentEventBus(source = get(), scope = get(environmentScope)) }
    single { IssuedAiCredentialSource(service = get(), scope = get(environmentScope), clock = get()) }
    single { AiCredentialResolver(ownKeys = get(), issued = get()) }
    single {
        AiModelMenuRepository(service = get(), storage = get(), scope = get(environmentScope), clock = get())
    }
    single { AiModelSelection(configuration.allowsCustomAiModels) }
}
