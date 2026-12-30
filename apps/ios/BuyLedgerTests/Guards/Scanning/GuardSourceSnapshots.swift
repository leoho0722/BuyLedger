//
//  GuardSourceSnapshots.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/30.
//

import Foundation

/// 多個守門測試共用的唯讀掃描結果，每個目錄與處理方式在一次測試執行中只處理一次
enum GuardSourceSnapshots {

    // MARK: - Properties

    /// App 正式原始碼，移除註解與字串
    static let strippedApp = load("BuyLedger", process: StrippedSwiftSource.init)

    /// App 正式原始碼，以設計系統守門的詞法規則移除註解與字串
    static let designSystemStrippedApp = load("BuyLedger", process: DesignSystemStrippedSource.init)

    /// App 正式原始碼，註解與字串換成空格
    static let blankedApp = load("BuyLedger", process: BlankedSwiftSource.init)

    /// 無障礙識別碼 target 的原始碼，註解與字串換成空格
    static let blankedAccessibilityIDs = load(
        "BuyLedgerAccessibilityIDs",
        process: BlankedSwiftSource.init
    )

    /// Unit test 原始碼，註解與字串換成空格
    static let blankedUnitTests = load("BuyLedgerTests", process: BlankedSwiftSource.init)

    /// UI test 原始碼，註解與字串換成空格
    static let blankedUITests = load("BuyLedgerUITests", process: BlankedSwiftSource.init)
}

// MARK: - Internal Method

extension GuardSourceSnapshots {

    /// 讀取並處理 iOS 平台目錄下的一個原始碼目錄
    ///
    /// - Parameters:
    ///   - path: 相對於 iOS 平台目錄的路徑
    ///   - process: 對單一檔案內容做的詞法處理
    /// - Returns: 掃描結果，讀不到任何 Swift 檔案時為失敗
    static func load<Processed: Sendable>(
        _ path: String,
        process: (String) -> Processed
    ) -> Result<SwiftSourceSnapshot<Processed>, SwiftSourceError> {
        Result<SwiftSourceSnapshot<Processed>, any Error> {
            let root = TestPaths.iosRoot.appending(path: path)
            let snapshot = try SwiftSourceSnapshot(root: root, process: process)
            guard !snapshot.files.isEmpty else {
                throw SwiftSourceError.noSwiftFiles(path: root.path)
            }
            return snapshot
        }
        .mapError { $0 as? SwiftSourceError ?? .readFailed(underlying: $0) }
    }
}
