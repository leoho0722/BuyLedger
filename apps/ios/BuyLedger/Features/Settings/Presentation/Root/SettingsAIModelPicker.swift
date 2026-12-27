//
//  SettingsAIModelPicker.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/27.
//

import SwiftUI

/// 選擇 AI 摘要模型的畫面，選項與名稱來自後端提供的選單
struct SettingsAIModelPicker: View {

    // MARK: - Properties

    /// 設定頁的畫面值，提供目前的模型、可以選擇的模型與是否可以自行輸入
    let viewState: SettingsViewState

    /// 選擇或輸入模型時執行的回呼
    ///
    /// - Parameter modelID: 模型代碼
    let onSelect: (_ modelID: String) -> Void

    // MARK: - Body

    /// 嵌入設定頁導覽堆疊的模型清單
    var body: some View {
        OptionPickerSheet(
            title: "settings.preference.label.selectAiModel",
            options: viewState.aiModelOptions.models.map(\.id),
            selection: .single(selected: viewState.aiModel.id, onSelect: onSelect),
            addition: addition,
            emptyState: .init(
                title: "settings.preference.label.modelsAvailable",
                description: viewState.allowsCustomAIModel
                    ? "settings.preference.message.enterCustomModel"
                    : "settings.preference.message.aiModelsUnavailable"
            ),
            labeling: labeling,
            isEmbedded: true
        )
    }
}

// MARK: - Private Method

private extension SettingsAIModelPicker {

    /// 自行輸入模型名稱的入口，不允許時為 `nil`
    var addition: OptionPickerSheet.Addition? {
        guard viewState.allowsCustomAIModel else {
            return nil
        }
        return .prompt(
            .init(
                buttonTitle: "settings.preference.label.customModel",
                title: "settings.preference.label.customAiModel",
                message: "settings.preference.message.enterModelName",
                placeholder: "settings.preference.message.modelNameFor"
            ),
            onAdd: onSelect
        )
    }

    /// 以選單的名稱顯示模型代碼
    var labeling: OptionPickerSheet.Labeling {
        let models = viewState.aiModelOptions.models
        return .init(
            displayName: { modelID in
                let model = models.first {
                    $0.id == modelID
                }
                return model?.name ?? modelID
            },
            searchKeywords: { $0 }
        )
    }
}

// MARK: - Preview

#if DEBUG

#Preview("orders.general.label.model") {
    NavigationStack {
        SettingsAIModelPicker(viewState: .sample) { _ in
        }
    }
}

#endif
