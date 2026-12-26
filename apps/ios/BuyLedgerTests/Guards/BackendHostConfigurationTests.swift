//
//  BackendHostConfigurationTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation
import Testing

@testable import BuyLedger

/// 後端主機名稱設定的守門：`Info.plist`、設定範本與程式碼的名稱不一致時，所有後端請求都會失敗，編譯看不出來
struct BackendHostConfigurationTests {

    /// 驗證產物帶有程式碼讀取的設定；失敗訊息不印出設定值
    @Test
    func info_產物_帶有主機名稱的設定() {
        // Given
        let key = BackendClient.hostConfigurationKey

        // When
        let isPresent = Bundle.main.object(forInfoDictionaryKey: key) is String

        // Then
        #expect(isPresent)
    }

    // spectra-scenario: backend-client-access / A fresh clone without a configured host
    /// 驗證提交的範本替每個建置設定填了連不到的假主機
    ///
    /// - Parameter configuration: 建置設定的名稱
    /// - Throws: 範本讀取失敗時丟出錯誤
    @Test(arguments: ["Debug", "Release"])
    func template_每個建置設定_使用假的主機名稱(configuration: String) throws {
        // Given
        let template = try String(
            contentsOf: TestPaths.iosRoot
                .appending(path: "BuyLedger/Resources/Config.example.xcconfig"),
            encoding: .utf8
        )
        let prefix = "\(BackendClient.hostConfigurationKey)[config=\(configuration)] = "

        // When
        let hosts = template.components(separatedBy: "\n")
            .filter { $0.hasPrefix(prefix) }
            .map { $0.dropFirst(prefix.count) }

        // Then
        #expect(hosts.count == 1)
        #expect(hosts.allSatisfy { $0.hasSuffix(".invalid") })
    }
}
