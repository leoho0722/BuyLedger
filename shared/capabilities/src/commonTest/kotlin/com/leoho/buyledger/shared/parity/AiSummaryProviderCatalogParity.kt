package com.leoho.buyledger.shared.parity

import com.leoho.buyledger.shared.capabilities.AiSummaryProviderOption
import kotlinx.serialization.Serializable

/** AI 摘要供應商目錄，對照檔由 Swift 的 `AISummaryProvider` 錄製 */
internal object AiSummaryProviderCatalogParity :
    ParitySubject<AiSummaryProviderCatalogParity.Input, AiSummaryProviderCatalogParity.Catalog>(
        Input.serializer(),
        Catalog.serializer(),
    ) {

    /**
     * 讀出共用模組的供應商目錄
     *
     * @param input 沒有內容的輸入
     * @return 整份目錄
     */
    override fun compute(input: Input): Catalog = Catalog(
        defaultProviderId = AiSummaryProviderOption.defaultOption.id,
        providers = AiSummaryProviderOption.all.map {
            Provider(it.id, it.defaultModel, it.candidateModels, it.credentialName)
        },
    )

    /** 目錄沒有輸入 */
    @Serializable
    object Input

    /**
     * 整份目錄
     *
     * @property defaultProviderId 沒有設定或代碼認不得時使用的供應商代碼
     * @property providers 全部供應商，依選單顯示的順序
     */
    @Serializable
    class Catalog(val defaultProviderId: String, val providers: List<Provider>)

    /**
     * 一個供應商的設定
     *
     * @property id 供應商代碼
     * @property defaultModel 沒有指定模型時使用的模型
     * @property candidateModels 模型選單的候選模型
     * @property credentialName 內建金鑰的設定名稱
     */
    @Serializable
    class Provider(
        val id: String,
        val defaultModel: String,
        val candidateModels: List<String>,
        val credentialName: String,
    )
}
