//
//  GuardSourceSnapshots.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/30.
//

/// 多個守門測試共用的唯讀掃描結果，每個目錄與處理方式在一次測試執行中只處理一次
enum GuardSourceSnapshots {

    // MARK: - Properties

    /// App 正式原始碼，移除註解與字串
    static let strippedApp = Result {
        try SwiftSourceSnapshot(iosPath: "BuyLedger", process: StrippedSwiftSource.init)
    }

    /// App 正式原始碼，以設計系統守門的詞法規則移除註解與字串
    static let designSystemStrippedApp = Result {
        try SwiftSourceSnapshot(iosPath: "BuyLedger", process: DesignSystemStrippedSource.init)
    }

    /// App 正式原始碼，註解與字串換成空格
    static let blankedApp = Result {
        try SwiftSourceSnapshot(iosPath: "BuyLedger", process: BlankedSwiftSource.init)
    }

    /// 無障礙識別碼 target 的原始碼，註解與字串換成空格
    static let blankedAccessibilityIDs = Result {
        try SwiftSourceSnapshot(
            iosPath: "BuyLedgerAccessibilityIDs",
            process: BlankedSwiftSource.init
        )
    }

    /// Unit test 原始碼，註解與字串換成空格
    static let blankedUnitTests = Result {
        try SwiftSourceSnapshot(iosPath: "BuyLedgerTests", process: BlankedSwiftSource.init)
    }

    /// UI test 原始碼，註解與字串換成空格
    static let blankedUITests = Result {
        try SwiftSourceSnapshot(iosPath: "BuyLedgerUITests", process: BlankedSwiftSource.init)
    }
}
