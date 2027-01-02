//
//  BackendHostConfigurationTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation
import Testing

@testable import BuyLedger

/// 安裝檔設定的守門：主機名稱在 `Info.plist`、設定範本與程式碼要一致，而且沒有其他會進入安裝檔的設定
struct BackendHostConfigurationTests {

    // MARK: - Properties

    /// `apps/ios` 目錄的位置
    private let paths = TestPaths()

    /// 驗證產物帶有程式碼讀取的設定；失敗訊息不印出設定值
    @Test
    func info_產物_帶有主機名稱的設定() {
        // Given
        let key = BackendClient.ConfigurationKey.host.rawValue

        // When
        let isPresent = Bundle.main.object(forInfoDictionaryKey: key) is String

        // Then
        #expect(isPresent)
    }

    // spectra-scenario: api-key-handling / Inspecting a release archive
    /// 驗證 `Info.plist` 只有已知的設定；裡面的值任何人都能從安裝檔取出，新增前要確認不是供應商的 Key
    ///
    /// - Throws: 讀取或解析 `Info.plist` 失敗時丟出錯誤
    @Test
    func info_專案的設定_只有已知的項目() throws {
        // Given
        let url = paths.iosRoot.appending(path: "BuyLedger/Resources/Info.plist")

        // When
        let info = try PropertyListSerialization.propertyList(
            from: Data(contentsOf: url),
            format: nil
        )
        let keys = try #require(info as? [String: Any]).keys

        // Then
        #expect(
            Set(keys) == [
                "BACKEND_HOST", "FIREBASE_ANALYTICS_COLLECTION_ENABLED",
                "FirebaseAppCheckTokenAutoRefreshEnabled",
                "FirebaseCrashlyticsCollectionEnabled",
                "GOOGLE_ANALYTICS_IDFV_COLLECTION_ENABLED",
                "ITSAppUsesNonExemptEncryption",
                "firebase_performance_collection_enabled",
            ]
        )
    }

    // spectra-scenario: api-key-handling / Inspecting a release archive
    /// 驗證提交的範本只定義主機名稱，照著範本設定不會把供應商的 Key 放進安裝檔
    ///
    /// - Throws: 範本讀取失敗時丟出錯誤
    @Test
    func template_定義的設定_只有主機名稱() throws {
        // Given
        let template = try readTemplate()

        // When
        let names = template.components(separatedBy: "\n")
            .filter { !$0.hasPrefix("//") && $0.contains("=") }
            .map { String($0.prefix { $0.isLetter || $0.isNumber || $0 == "_" }) }

        // Then
        #expect(Set(names) == [BackendClient.ConfigurationKey.host.rawValue])
    }

    // spectra-scenario: backend-client-access / A fresh clone without a configured host
    /// 驗證提交的範本替每個建置設定填了連不到的假主機
    ///
    /// - Parameter configuration: 建置設定的名稱
    /// - Throws: 範本讀取失敗時丟出錯誤
    @Test(arguments: ["Debug", "Release"])
    func template_每個建置設定_使用假的主機名稱(configuration: String) throws {
        // Given
        let template = try readTemplate()
        let prefix = "\(BackendClient.ConfigurationKey.host.rawValue)[config=\(configuration)] = "

        // When
        let hosts = template.components(separatedBy: "\n")
            .filter { $0.hasPrefix(prefix) }
            .map { $0.dropFirst(prefix.count) }

        // Then
        #expect(hosts.count == 1)
        #expect(hosts.allSatisfy { $0.hasSuffix(".invalid") })
    }
}

// MARK: - Private Method

private extension BackendHostConfigurationTests {

    /// 讀取提交的設定範本
    ///
    /// - Returns: 範本的內容
    /// - Throws: 檔案讀取失敗時丟出錯誤
    func readTemplate() throws -> String {
        try String(
            contentsOf: paths.iosRoot
                .appending(path: "BuyLedger/Resources/Config.example.xcconfig"),
            encoding: .utf8
        )
    }
}
