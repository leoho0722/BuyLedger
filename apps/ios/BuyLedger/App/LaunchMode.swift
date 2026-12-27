//
//  LaunchMode.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/26.
//

/// 這次啟動的執行方式，決定要不要初始化 Firebase
enum LaunchMode: CaseIterable {

    /// 使用者或開發者開啟的 App，也包含 Preview
    case standard

    /// 單元測試的 host
    case unitTest

    /// 帶 UI 測試啟動參數；只有 Debug 會出現
    case uiTest
}

// MARK: - Computed Properties

extension LaunchMode {

    /// 由執行環境與啟動參數判斷出的執行方式
    static var current: Self {
        if RuntimeEnvironment.isUnitTesting {
            return .unitTest
        }
#if DEBUG
        if BLUITestConfiguration.current.isEnabled {
            return .uiTest
        }
#endif
        return .standard
    }
}
