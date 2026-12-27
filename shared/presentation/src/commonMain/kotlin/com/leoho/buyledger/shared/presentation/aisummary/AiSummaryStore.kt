package com.leoho.buyledger.shared.presentation.aisummary

import com.leoho.buyledger.shared.capabilities.AiCredentialResolver
import com.leoho.buyledger.shared.capabilities.AiSummaryGenerator
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreRuntime

/**
 * 建立 AI 摘要畫面的 Store 並立刻開始產生摘要，不等畫面出現；在主執行緒呼叫
 *
 * @param runtime 所有 Store 共用的執行環境
 * @param generator 產生摘要的平台能力
 * @param credentials 決定要用哪一個憑證
 * @param prompt 已組好的摘要指令
 * @param providerId 供應商代碼
 * @param model 供應商的模型名稱
 * @return 已經開始產生摘要的新 Store，用完要呼叫 [Store.close]
 */
public fun makeAiSummaryStore(
    runtime: StoreRuntime,
    generator: AiSummaryGenerator,
    credentials: AiCredentialResolver,
    prompt: String,
    providerId: String,
    model: String,
): Store<AiSummaryState, AiSummaryIntent, AiSummaryOutput> =
    Store(AiSummaryReducer(generator, credentials, prompt, providerId, model), runtime).also { it.send(Started) }
