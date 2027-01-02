//
//  AppLanguageMappingTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import Testing

@testable import BuyLedger

/// `AppLanguage` 和共用模組的語言互相對映的單元測試
struct AppLanguageMappingTests {

    /// 驗證 App 的兩種語言各對映成共用模組的語言，再對映回來不變
    @Test("App 的語言和共用模組的語言互相對映")
    func sharedLanguage_兩種語言_互相對映() {
        // Given
        let languages: [AppLanguage] = [.traditionalChinese, .english]

        // When
        let sharedLanguages = languages.map(\.sharedLanguage)

        // Then
        #expect(sharedLanguages == [.TRADITIONAL_CHINESE, .ENGLISH])
        #expect(sharedLanguages.map { AppLanguage($0) } == languages)
        #expect(sharedLanguages.map(\.storedValue) == languages.map(\.rawValue))
    }
}
