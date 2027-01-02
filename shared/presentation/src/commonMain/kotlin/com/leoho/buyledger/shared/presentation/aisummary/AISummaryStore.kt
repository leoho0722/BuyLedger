package com.leoho.buyledger.shared.presentation.aisummary

import com.leoho.buyledger.shared.capabilities.AICredentialResolver
import com.leoho.buyledger.shared.capabilities.AIModelMenuRepository
import com.leoho.buyledger.shared.capabilities.AIModelSelection
import com.leoho.buyledger.shared.capabilities.AISummaryGenerator
import com.leoho.buyledger.shared.presentation.Store
import com.leoho.buyledger.shared.presentation.StoreRuntime

/**
 * 建立 AI 摘要畫面的 Store 並立刻開始產生摘要，不等畫面出現；在主執行緒呼叫
 *
 * @param runtime 所有 Store 共用的執行環境
 * @param generator 產生摘要的平台能力
 * @param credentials 決定要用哪一個憑證
 * @param menus 後端提供的模型選單
 * @param selection 決定要用哪一個模型
 * @param prompt 已組好的摘要指令
 * @param providerId 供應商代碼
 * @param chosenModel 使用者選擇的模型；`null` 代表跟隨預設
 * @return 已經開始產生摘要的新 Store，用完要呼叫 [Store.close]
 */
public fun makeAISummaryStore(
    runtime: StoreRuntime,
    generator: AISummaryGenerator,
    credentials: AICredentialResolver,
    menus: AIModelMenuRepository,
    selection: AIModelSelection,
    prompt: String,
    providerId: String,
    chosenModel: String?,
): Store<AISummaryState, AISummaryIntent, AISummaryOutput> {
    val reducer = AISummaryReducer(
        generator = generator,
        credentials = credentials,
        menus = menus,
        selection = selection,
        prompt = prompt,
        providerId = providerId,
        chosenModel = chosenModel,
    )
    return Store(reducer, runtime).also { it.send(Started) }
}
