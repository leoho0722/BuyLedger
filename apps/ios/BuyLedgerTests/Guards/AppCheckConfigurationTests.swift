//
//  AppCheckConfigurationTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation
import Testing

/// App Check 的提供者、自動更新與 App Attest 環境的守門；設定錯誤時只有實機的正式版會失敗，測試與模擬器看不出來
struct AppCheckConfigurationTests {

    /// 驗證除錯用的提供者只出現在 `#if DEBUG` 之內，Release 沒有辦法選到它
    ///
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test
    func debugProvider_App原始碼_只在Debug區塊內() throws {
        // Given
        let root = TestPaths.iosRoot.appending(path: "BuyLedger")
        let sources = try SwiftSourceFiles.strippedSources(under: root)

        // When
        let mentioned = sources.filter { $0.value.contains(Self.debugProviderName) }
        let outsideDebug = sources.filter { hasDebugProviderOutsideDebug(in: $0.value) }

        // Then
        #expect(!mentioned.isEmpty)
        #expect(outsideDebug.isEmpty, "\(outsideDebug.keys.sorted())")
    }

    /// 驗證判斷方式分得出 `#else`、巢狀的條件與結束之後的程式碼
    ///
    /// - Parameter sample: 原始碼與預期的判斷結果
    @Test(arguments: AppCheckConfigurationTests.samples)
    func hasDebugProviderOutsideDebug_合成原始碼_分得出區塊內外(sample: Sample) {
        #expect(hasDebugProviderOutsideDebug(in: sample.source) == sample.isOutside)
    }

    /// 驗證產物關閉 token 的自動更新，沒有使用需要後端的功能時不會向 Firebase 送出驗證請求
    ///
    /// SDK 會把程式碼設定的值存進偏好並優先使用，所以程式碼也不可設定它
    ///
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test
    func autoRefresh_產物與原始碼_只由Info關閉() throws {
        // Given
        let root = TestPaths.iosRoot.appending(path: "BuyLedger")

        // When
        let value = Bundle.main.object(
            forInfoDictionaryKey: "FirebaseAppCheckTokenAutoRefreshEnabled"
        )
        let sources = try SwiftSourceFiles.strippedSources(under: root)

        // Then
        #expect(value as? Bool == false)
        #expect(sources.filter { $0.value.contains("isTokenAutoRefreshEnabled") }.isEmpty)
    }

    /// 驗證 App 使用的 entitlements 選擇 App Attest 的正式環境，App Check 不接受開發環境的證明
    ///
    /// - Throws: 專案檔或 entitlements 讀取失敗時丟出錯誤
    @Test
    func entitlements_專案設定的檔案_使用正式環境() throws {
        // Given
        let project = try String(
            contentsOf: TestPaths.iosRoot.appending(path: "BuyLedger.xcodeproj/project.xcproj"),
            encoding: .utf8
        )
        let setting = /"CODE_SIGN_ENTITLEMENTS": "([^"]+)"/

        // When
        let paths = project.matches(of: setting).map { String($0.output.1) }

        // Then
        let entitlementsPath = try #require(paths.first)
        let data = try Data(contentsOf: TestPaths.iosRoot.appending(path: entitlementsPath))
        let entitlements = try #require(
            PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        )
        #expect(paths.count == 1)
        #expect(
            entitlements["com.apple.developer.devicecheck.appattest-environment"] as? String
                == "production"
        )
    }
}

// MARK: - Nested Types

extension AppCheckConfigurationTests {

    /// 一段合成的原始碼與預期的判斷結果
    struct Sample: Sendable {

        /// 原始碼
        let source: String

        /// 除錯用的提供者是否出現在 `#if DEBUG` 之外
        let isOutside: Bool
    }
}

// MARK: - Private Method

private extension AppCheckConfigurationTests {

    /// 除錯用提供者的型別名稱開頭，工廠與提供者都包含在內
    static let debugProviderName = "AppCheckDebugProvider"

    /// 判斷方式要分得出來的寫法
    static let samples = [
        Sample(source: "#if DEBUG\nAppCheckDebugProviderFactory()\n#endif", isOutside: false),
        Sample(
            source: "#if DEBUG\n#if os(iOS)\nAppCheckDebugProviderFactory()\n#endif\n#endif",
            isOutside: false
        ),
        Sample(source: "AppCheckDebugProviderFactory()", isOutside: true),
        Sample(source: "#if DEBUG\n#else\nAppCheckDebugProviderFactory()\n#endif", isOutside: true),
        Sample(source: "#if !DEBUG\nAppCheckDebugProviderFactory()\n#endif", isOutside: true),
        Sample(source: "#if DEBUG\n#endif\nAppCheckDebugProvider(app: app)", isOutside: true),
    ]

    /// 判斷除錯用的提供者是否出現在 `#if DEBUG` 之外
    ///
    /// - Parameter source: 去掉註解與字串的原始碼
    /// - Returns: 有任何一處不在 `#if DEBUG` 之內時為 `true`
    func hasDebugProviderOutsideDebug(in source: String) -> Bool {
        var isDebugBranches: [Bool] = []
        for line in source.components(separatedBy: "\n") {
            let directive = line.trimmingCharacters(in: .whitespaces)
            if directive.hasPrefix("#if") {
                isDebugBranches.append(directive == "#if DEBUG")
            } else if directive.hasPrefix("#else") {
                isDebugBranches[isDebugBranches.count - 1] = false
            } else if directive.hasPrefix("#endif") {
                isDebugBranches.removeLast()
            } else if line.contains(Self.debugProviderName), !isDebugBranches.contains(true) {
                return true
            }
        }
        return false
    }
}
