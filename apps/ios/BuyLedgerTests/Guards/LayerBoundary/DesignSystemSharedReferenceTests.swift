//
//  DesignSystemSharedReferenceTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import Testing

/// `DesignSystemSharedReferenceScanner` 的守門測試，守住設計系統不認得共用模組與 Store 宿主
struct DesignSystemSharedReferenceTests {

    @Test("共用模組的引入、完整限定名稱與 Store 宿主型別都算違規", arguments: [
        ("import BuyLedgerShared", "BuyLedgerShared"),
        ("import BuyLedgerSharedPresentation", "BuyLedgerSharedPresentation"),
        ("import struct BuyLedgerSharedCoreModel.Money", "BuyLedgerSharedCoreModel"),
        ("let money: BuyLedgerShared.Money", "BuyLedgerShared"),
        ("let host: SharedStoreHost<State, Intent, Never>", "SharedStoreHost"),
        ("SharedStoreContainerView(entry) { }", "SharedStoreContainerView"),
    ])
    func violations_引用共用模組或宿主型別_回報名稱(source: String, reference: String) throws {
        // Given
        let hostTypeNames: Set<String> = ["SharedStoreContainerView", "SharedStoreHost"]
        let expected = DesignSystemSharedReferenceScanner.Violation(
            file: "Sample.swift",
            line: 1,
            reference: reference
        )
        let scanner = DesignSystemSharedReferenceScanner(
            sources: SwiftSourceSnapshot(),
            hostTypeNames: hostTypeNames
        )

        // When
        let violations = try scanner.violations(in: source, file: "Sample.swift")

        // Then
        #expect(violations == [expected])
    }

    @Test("註解、字串、系統模組與名稱相近的識別字不算違規", arguments: [
        "// import BuyLedgerShared",
        "/*\n SharedStoreHost\n */",
        #"let text = "SharedStoreHost""#,
        "import SwiftUI",
        "let host: SharedStoreHosting",
        "let ledger: BuyLedgerAccessibility",
    ])
    func violations_不是共用引用_沒有命中(source: String) throws {
        // Given
        let hostTypeNames: Set<String> = ["SharedStoreContainerView", "SharedStoreHost"]
        let scanner = DesignSystemSharedReferenceScanner(
            sources: SwiftSourceSnapshot(),
            hostTypeNames: hostTypeNames
        )

        // When
        let violations = try scanner.violations(in: source, file: "Sample.swift")

        // Then
        #expect(violations.isEmpty)
    }

    @Test("宿主型別清單收得到共用 Store 的型別")
    func sharedStoreTopLevelDeclarationNames_宿主目錄_收錄宿主型別() throws {
        // Given
        let anchorNames: Set<String> = [
            "SharedStoreContainerView",
            "SharedStoreHandle",
            "SharedStoreHost",
        ]
        let scanner = LayerBoundaryScanner(sources: try GuardSourceSnapshots.strippedApp.get())

        // When
        let names = try scanner.sharedStoreTopLevelDeclarationNames()

        // Then
        #expect(anchorNames.subtracting(names).isEmpty)
    }

    // spectra-scenario: app-layer-boundaries / The design system does not import shared presentation code
    @Test("設計系統不引入共用模組，也不引用 Store 的宿主型別")
    func scan_設計系統目錄_不引用共用模組與宿主型別() throws {
        // Given
        let sources = try GuardSourceSnapshots.strippedApp.get()
        let scanner = DesignSystemSharedReferenceScanner(
            sources: sources.subdirectory("Shared/DesignSystem"),
            hostTypeNames: try LayerBoundaryScanner(sources: sources)
                .sharedStoreTopLevelDeclarationNames()
        )

        // When
        let result = try scanner.scan()

        // Then
        let description = result.violations
            .map { "\($0.file):\($0.line) (\($0.reference))" }
            .joined(separator: "、")
        #expect(result.scannedFileCount > 0, "設計系統目錄沒有掃描到 Swift 檔")
        #expect(result.violations.isEmpty, "設計系統不得引用共用模組或 Store 宿主：\(description)")
    }
}
