package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.aisummary.AISummaryIntent
import com.leoho.buyledger.shared.presentation.aisummary.AISummaryOutput
import com.leoho.buyledger.shared.presentation.aisummary.AISummaryState
import com.leoho.buyledger.shared.presentation.aisummary.makeAISummaryStore
import org.koin.core.Koin

/**
 * 建立 AI 摘要的 Store
 *
 * @param prompt 已組好的摘要指令
 * @param providerId 供應商代碼
 * @param chosenModel 使用者選擇的模型；`null` 代表跟隨預設
 * @return 已經開始產生摘要的新 Store
 */
internal fun Koin.buildAISummaryStore(
    prompt: String,
    providerId: String,
    chosenModel: String?,
): Store<AISummaryState, AISummaryIntent, AISummaryOutput> = makeAISummaryStore(
    runtime = get(),
    generator = get(),
    credentials = get(),
    menus = get(),
    selection = get(),
    prompt = prompt,
    providerId = providerId,
    chosenModel = chosenModel,
)
