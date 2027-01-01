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

    // MARK: - Init

    /// 由執行環境判斷這次啟動的執行方式
    ///
    /// - Parameter environment: 目前的執行環境
    init(environment: RuntimeEnvironment) {
        if environment.isUnitTesting {
            self = .unitTest
            return
        }
#if DEBUG
        if environment.isUITesting {
            self = .uiTest
            return
        }
#endif
        self = .standard
    }
}
