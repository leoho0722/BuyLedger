//
//  DependencyScanRule.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/28.
//

/// 依賴規範掃描器提供的規則
enum DependencyScanRule: CaseIterable, Sendable {

    /// 禁止匯入已移除的 `ComposableArchitecture` 與 `Dependencies`
    case removedFramework

    /// 限制 Feature 與 Service 的依賴邊界
    case featureBoundary

    /// 禁止讀取 `PersistenceContainer.shared`；App 也不得宣告 `shared` 靜態屬性
    case sharedContainer

    /// 禁止 App target 附掛 SwiftData model container
    case appModelContainer

    /// 組裝根以外不得讀取系統的時間、曆法、時區、語系、時鐘與隨機識別碼
    case systemValue
}
