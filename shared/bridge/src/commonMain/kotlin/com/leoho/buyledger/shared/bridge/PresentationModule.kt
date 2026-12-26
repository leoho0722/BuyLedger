package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.presentation.campaigns.CampaignAutoCloseSchedule
import org.koin.core.module.Module
import org.koin.dsl.module

/**
 * 不隨畫面的 Store 重建的物件；Store 本身不登記在容器
 *
 * @return 註冊 [CampaignAutoCloseSchedule] 單例的模組
 */
internal fun presentationModule(): Module = module {
    single { CampaignAutoCloseSchedule() }
}
