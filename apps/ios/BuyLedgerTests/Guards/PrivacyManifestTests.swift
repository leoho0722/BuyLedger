//
//  PrivacyManifestTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/7/29.
//

import Foundation
import Testing

/// 隱私清單與 Firebase 相關 plist 的單元測試，直接讀取 source tree 內的 plist 逐項檢查
struct PrivacyManifestTests {

    // spectra-scenario: telemetry-transparency / Required-reason API usage is declared
    // spectra-scenario: telemetry-transparency / Data that the AI provider keeps is declared
    /// 驗證隱私宣告含三種系統 API 的存取理由與指定的七種資料類別，DeviceID 用途為分析與 App 功能，且未追蹤、無追蹤網域
    ///
    /// - Throws: 隱私宣告讀取或必要欄位驗證失敗時丟出錯誤
    @Test
    func propertyList_隱私宣告_包含必要理由與遙測資料() throws {
        // Given
        let path = "BuyLedger/Resources/PrivacyInfo.xcprivacy"

        // When
        let manifest = try Self.propertyList(at: path)

        // Then
        let accessedAPIs = try #require(manifest["NSPrivacyAccessedAPITypes"] as? [[String: Any]])
        let declaredReasons = try accessedAPIs.map { entry in
            [
                try #require(entry["NSPrivacyAccessedAPIType"] as? String): try #require(
                    entry["NSPrivacyAccessedAPITypeReasons"] as? [String]
                ),
            ]
        }
        // 磁碟空間：匯入前確認夠放冷備份與照片；檔案時間：共用模組清理 App 自己的照片檔
        #expect(
            declaredReasons == [
                ["NSPrivacyAccessedAPICategoryDiskSpace": ["E174.1"]],
                ["NSPrivacyAccessedAPICategoryFileTimestamp": ["C617.1"]],
                ["NSPrivacyAccessedAPICategoryUserDefaults": ["CA92.1"]],
            ]
        )

        let collectedDataTypes = try #require(
            manifest["NSPrivacyCollectedDataTypes"] as? [[String: Any]]
        )
        let declaredTypes = Set(
            try collectedDataTypes.map {
                try #require($0["NSPrivacyCollectedDataType"] as? String)
            }
        )
        // 大略位置：分析與效能服務由 IP 位址推得；其他使用者內容：AI 總結傳出的商品明細
        #expect(
            declaredTypes == [
                "NSPrivacyCollectedDataTypeCoarseLocation",
                "NSPrivacyCollectedDataTypeCrashData",
                "NSPrivacyCollectedDataTypeDeviceID",
                "NSPrivacyCollectedDataTypeOtherDiagnosticData",
                "NSPrivacyCollectedDataTypeOtherUserContent",
                "NSPrivacyCollectedDataTypePerformanceData",
                "NSPrivacyCollectedDataTypeProductInteraction",
            ]
        )

        let deviceIDEntry = try #require(
            collectedDataTypes.first {
                $0["NSPrivacyCollectedDataType"] as? String == "NSPrivacyCollectedDataTypeDeviceID"
            }
        )
        let deviceIDPurposes = try #require(
            deviceIDEntry["NSPrivacyCollectedDataTypePurposes"] as? [String]
        )
        #expect(
            Set(deviceIDPurposes) == [
                "NSPrivacyCollectedDataTypePurposeAnalytics",
                "NSPrivacyCollectedDataTypePurposeAppFunctionality",
            ]
        )
        #expect(manifest["NSPrivacyTracking"] as? Bool == false)
        #expect((manifest["NSPrivacyTrackingDomains"] as? [String])?.isEmpty == true)
    }

    // spectra-scenario: telemetry-transparency / Manifest is present in the built product
    /// 驗證建置出來的 App 帶有隱私宣告，內容和原始檔相同
    ///
    /// - Throws: App 內沒有隱私宣告或讀取失敗時丟出錯誤
    @Test("建置出來的 App 帶有隱私宣告")
    func propertyList_建置出來的App_隱私宣告和原始檔相同() throws {
        // Given
        let source = try Self.propertyList(at: "BuyLedger/Resources/PrivacyInfo.xcprivacy")

        // When
        let url = try #require(
            Bundle.main.url(forResource: "PrivacyInfo", withExtension: "xcprivacy")
        )
        let built = try PropertyListSerialization.propertyList(
            from: Data(contentsOf: url),
            format: nil
        )

        // Then
        #expect(built as? NSDictionary == source as NSDictionary)
    }

    // spectra-scenario: telemetry-transparency / App verification data is declared
    /// 驗證連結 App Check 時申報它送出的兩類資料：attestation 對應裝置 ID，Firebase user agent 對應其他診斷資料
    ///
    /// - Throws: 專案檔、隱私宣告讀取或必要欄位驗證失敗時丟出錯誤
    @Test(
        arguments: [
            "NSPrivacyCollectedDataTypeDeviceID",
            "NSPrivacyCollectedDataTypeOtherDiagnosticData",
        ]
    )
    func propertyList_連結AppCheck_申報送出的資料(dataType: String) throws {
        // Given
        let project = try String(
            contentsOf: Self.sourceURL(for: "BuyLedger.xcodeproj/project.xcproj"),
            encoding: .utf8
        )
        try #require(project.contains(#""product-name": "FirebaseAppCheck""#))

        // When
        let manifest = try Self.propertyList(at: "BuyLedger/Resources/PrivacyInfo.xcprivacy")

        // Then
        let entries = try #require(manifest["NSPrivacyCollectedDataTypes"] as? [[String: Any]])
        let entry = try #require(
            entries.first { $0["NSPrivacyCollectedDataType"] as? String == dataType }
        )
        let purposes = try #require(entry["NSPrivacyCollectedDataTypePurposes"] as? [String])
        #expect(purposes.contains("NSPrivacyCollectedDataTypePurposeAppFunctionality"))
        #expect(entry["NSPrivacyCollectedDataTypeLinked"] as? Bool == false)
        #expect(entry["NSPrivacyCollectedDataTypeTracking"] as? Bool == false)
    }

    // spectra-scenario: telemetry-transparency / Telemetry collection follows the stored choice
    /// 驗證 `Info.plist` 預設關閉三項收集，使用者同意之前就算沒有執行到 App 的程式也不收集
    ///
    /// - Parameter key: SDK 讀取的收集開關
    /// - Throws: App 屬性清單讀取失敗時丟出錯誤
    @Test(
        "App 的初始設定預設不收集",
        arguments: [
            "FIREBASE_ANALYTICS_COLLECTION_ENABLED",
            "FirebaseCrashlyticsCollectionEnabled",
            "firebase_performance_collection_enabled",
        ]
    )
    func propertyList_應用程式初始設定_預設不收集(key: String) throws {
        // Given
        let path = "BuyLedger/Resources/Info.plist"

        // When
        let info = try Self.propertyList(at: path)

        // Then
        #expect(info[key] as? Bool == false)
    }

    // spectra-scenario: telemetry-transparency / Usage records carry only the identifier of this installation
    /// 驗證 `Info.plist` 關閉供應商識別碼的收集；沒有關閉時，取不到廣告識別碼的 SDK 會改為收集它
    ///
    /// - Throws: App 屬性清單讀取失敗時丟出錯誤
    @Test
    func propertyList_供應商識別碼_不收集() throws {
        // Given
        let path = "BuyLedger/Resources/Info.plist"

        // When
        let info = try Self.propertyList(at: path)

        // Then
        #expect(info["GOOGLE_ANALYTICS_IDFV_COLLECTION_ENABLED"] as? Bool == false)
    }

    // spectra-scenario: telemetry-transparency / A misleading configuration value is not left in place
    /// 驗證 Google 服務設定範本與存在的正式設定檔都不含 `IS_ANALYTICS_ENABLED`，此旗標在 iOS 無效
    ///
    /// - Throws: Google 服務屬性清單讀取失敗時丟出錯誤
    @Test
    func propertyList_服務設定範本與正式檔_不含無效分析旗標() throws {
        // Given
        var configurationPaths = ["BuyLedger/Resources/GoogleService-Info.example.plist"]
        let realConfigurationPath = "BuyLedger/Resources/GoogleService-Info.plist"
        if FileManager.default.fileExists(atPath: Self.sourceURL(for: realConfigurationPath).path) {
            configurationPaths.append(realConfigurationPath)
        }

        // When
        let configurations = try configurationPaths.map { try Self.propertyList(at: $0) }

        // Then
        for servicesConfiguration in configurations {
            #expect(servicesConfiguration["IS_ANALYTICS_ENABLED"] == nil)
        }
    }
}

// MARK: - Private Method

private extension PrivacyManifestTests {

    /// 讀取 source tree 內的 plist，測試不依賴尚未產生的 build bundle
    ///
    /// - Parameter relativePath: 檔案相對路徑
    /// - Returns: plist 內容
    /// - Throws: plist 讀取或解析失敗時丟出錯誤
    static func propertyList(at relativePath: String) throws -> [String: Any] {
        let url = sourceURL(for: relativePath)
        let data = try Data(contentsOf: url)
        return try #require(
            PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any]
        )
    }

    /// 以 `TestPaths.iosRoot` 組出 source tree 內的檔案 URL
    ///
    /// - Parameter relativePath: 相對於 source tree 的檔案路徑
    /// - Returns: 對應的檔案 URL
    static func sourceURL(for relativePath: String) -> URL {
        TestPaths.iosRoot
            .appending(path: relativePath)
    }
}
