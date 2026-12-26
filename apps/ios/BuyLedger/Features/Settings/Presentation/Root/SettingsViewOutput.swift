//
//  SettingsViewOutput.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

/// 設定頁交給父層處理的輸出
enum SettingsViewOutput: Equatable, Sendable {

    /// 前往另一個畫面
    ///
    /// - Parameter destination: 要前往的目的地
    case navigate(AppDestination)

    /// 使用者修改了偏好
    ///
    /// - Parameter snapshot: 修改後的完整偏好
    case preferencesChanged(SettingsSnapshot)
}

// MARK: - Init

extension SettingsViewOutput {

    /// 由共用模組的輸出建立
    ///
    /// - Parameters:
    ///   - output: 共用模組的輸出
    ///   - reader: 讀取偏好以字串交出的值
    @MainActor
    init(_ output: any SharedPresentation.settings.SettingsOutput, reader: SharedFieldReader) {
        switch output.sealedType() {
        case .navigate(let navigate):
            self = .navigate(AppDestination(navigate.value.destination))

        case .preferencesChanged(let change):
            self = .preferencesChanged(SettingsSnapshot(change.value.preferences, reader: reader))
        }
    }
}
