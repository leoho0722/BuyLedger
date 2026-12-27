//
//  TelemetryImportScanTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/27.
//

import Foundation
import Testing

/// 遙測 SDK 的使用位置守門；其他檔案直接呼叫時，不會先確認使用者是否同意
struct TelemetryImportScanTests {

    // MARK: - Properties

    /// 可以匯入遙測 SDK 的檔案
    private let allowedPaths = ["Core/Telemetry/TelemetrySDK.swift"]

    /// 驗證 App 的正式原始碼只有列出的檔案匯入 Analytics、Crashlytics 與 Performance，包含匯入全部產品的 `Firebase`
    ///
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test("遙測 SDK 只由列出的檔案匯入")
    func telemetryImport_App原始碼_只出現在列出的檔案() throws {
        // Given
        let root = TestPaths.iosRoot.appending(path: "BuyLedger")
        let sources = try SwiftSourceFiles.strippedSources(under: root)

        // When
        let paths = telemetryImportPaths(in: sources)

        // Then
        #expect(paths == allowedPaths)
    }

    /// 驗證帶屬性與只匯入單一宣告的寫法都算，初始化與 App Check 的模組不算
    @Test("各種匯入的寫法都找得到")
    func telemetryImportPaths_合成原始碼_只列出遙測的匯入() {
        // Given
        let sources = [
            "A.swift": "import FirebaseAnalytics",
            "B.swift": "@preconcurrency import FirebaseCrashlytics",
            "C.swift": "import class FirebasePerformance.Performance",
            "D.swift": "import FirebaseCore\nimport FirebaseAppCheck",
            "E.swift": "import Firebase",
        ]

        // When
        let paths = telemetryImportPaths(in: sources)

        // Then
        #expect(paths == ["A.swift", "B.swift", "C.swift", "E.swift"])
    }

    /// 驗證進入點在建立共用容器之前就刪除先前留下的紀錄；移到後面時，SDK 可能已經開始送出
    ///
    /// - Throws: 進入點讀取失敗，或找不到其中一個呼叫時丟出錯誤
    @Test("進入點先刪除舊紀錄，再建立共用容器")
    func appInit_進入點原始碼_刪除舊紀錄早於建立共用容器() throws {
        // Given
        let root = TestPaths.iosRoot.appending(path: "BuyLedger/App")
        let sources = try SwiftSourceFiles.strippedSources(under: root)
        let source = try #require(sources["BuyLedgerApp.swift"])

        // When
        let discard = try #require(
            source.firstRange(of: "AppLaunchConfigurator.discardRecordsWithoutConsent(")
        )
        let container = try #require(
            source.firstRange(of: "AppLaunchConfigurator.startSharedContainer(")
        )

        // Then
        #expect(discard.lowerBound < container.lowerBound)
    }
}

// MARK: - Private Method

private extension TelemetryImportScanTests {

    /// 匯入遙測 SDK 的檔案
    ///
    /// - Parameter sources: 以相對路徑為鍵的原始碼
    /// - Returns: 依路徑排序的檔案
    func telemetryImportPaths(in sources: [String: String]) -> [String] {
        sources
            .filter {
                $0.value.contains(
                    /import\s+(\w+\s+)?Firebase(Analytics|Crashlytics|Performance)?(?![A-Za-z0-9_])/
                )
            }
            .keys.sorted()
    }
}
