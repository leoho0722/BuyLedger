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
    /// 驗證隱私宣告含三種系統 API 的存取理由與指定的五種資料類別，DeviceID 用途為分析與 App 功能，且未追蹤、無追蹤網域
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
        #expect(
            declaredTypes == [
                "NSPrivacyCollectedDataTypeCrashData",
                "NSPrivacyCollectedDataTypeDeviceID",
                "NSPrivacyCollectedDataTypeOtherDiagnosticData",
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

    /// 驗證 `Info.plist` 將 `FIREBASE_ANALYTICS_COLLECTION_ENABLED` 設為 `true`，分析收集由 App 的初始設定啟用
    ///
    /// - Throws: App 屬性清單讀取失敗時丟出錯誤
    @Test
    func propertyList_應用程式初始設定_啟用分析收集() throws {
        // Given
        let path = "BuyLedger/Resources/Info.plist"

        // When
        let info = try Self.propertyList(at: path)

        // Then
        #expect(info["FIREBASE_ANALYTICS_COLLECTION_ENABLED"] as? Bool == true)
    }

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
