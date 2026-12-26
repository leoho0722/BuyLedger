package com.leoho.buyledger.shared.bridge

import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.aisummary.AiSummaryIntent
import com.leoho.buyledger.shared.presentation.aisummary.AiSummaryOutput
import com.leoho.buyledger.shared.presentation.aisummary.AiSummaryState
import com.leoho.buyledger.shared.presentation.aisummary.makeAiSummaryStore
import org.koin.core.Koin

/**
 * 建立 AI 摘要的 Store
 *
 * @param prompt 已組好的摘要指令
 * @param providerId 供應商代碼
 * @param model 供應商的模型名稱
 * @return 已經開始產生摘要的新 Store
 */
internal fun Koin.buildAiSummaryStore(
    prompt: String,
    providerId: String,
    model: String,
): Store<AiSummaryState, AiSummaryIntent, AiSummaryOutput> =
    makeAiSummaryStore(
        runtime = get(),
        generator = get(),
        credentials = get(),
        prompt = prompt,
        providerId = providerId,
        model = model,
    )
