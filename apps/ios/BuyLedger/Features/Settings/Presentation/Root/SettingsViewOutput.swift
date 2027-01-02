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
}

// MARK: - Init

extension SettingsViewOutput {

    /// 由共用模組的輸出建立
    ///
    /// - Parameter output: 共用模組的輸出
    @MainActor
    init(_ output: any SharedPresentation.settings.SettingsOutput) {
        switch output.sealedType() {
        case .navigate(let navigate):
            self = .navigate(AppDestination(navigate.value.destination))
        }
    }
}
