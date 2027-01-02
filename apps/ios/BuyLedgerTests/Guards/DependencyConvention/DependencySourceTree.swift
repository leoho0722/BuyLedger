//
//  DependencySourceTree.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/28.
//

/// 原始碼屬於哪一棵目錄；決定各依賴規則是否適用
enum DependencySourceTree: Sendable {

    /// App 正式程式碼
    case production

    /// App 單元測試程式碼
    case unitTests

    /// App UI 測試程式碼
    case uiTests
}
