//
//  SharedBridgeInterfaceTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/23.
//

import Foundation
import Testing

/// 共用模組的 Swift 介面守門，比對提交的介面摘要、App 原始碼與 `SharedBridge/` 的測試
struct SharedBridgeInterfaceTests {

    // spectra-scenario: swift-export-interop / A type of another shared module reuses an app type name
    /// 驗證共用模組的短名稱都不與 App 的型別相同，同時 `import` 兩者的檔案才不必限定模組
    ///
    /// - Throws: 介面摘要或原始碼讀取失敗時丟出錯誤
    @Test
    func shortTypeNames_共用模組與App_沒有相同名稱() throws {
        // Given
        let summary = try interfaceSummary()
        let sources = try swiftSources(in: "BuyLedger")

        // When
        let sharedNames = shortTypeNames(in: summary)
        let appNames = appTypeNames(in: sources)

        // Then
        #expect(!sharedNames.isEmpty, "介面摘要沒有讀到型別")
        #expect(!appNames.isEmpty, "App 原始碼沒有讀到型別")
        #expect(sharedNames.intersection(appNames).sorted() == [])
    }

    /// 驗證 App 使用的共用模組的每個函式，包含型別的方法，都有 `SharedBridge/` 的測試呼叫
    ///
    /// - Throws: 介面摘要或原始碼讀取失敗時丟出錯誤
    /// - Note: 提到隱藏套件的函式可以編譯，呼叫時才終止行程
    /// - Note: 方法只比對名稱，不分辨屬於哪個型別；屬性不檢查
    /// - Note: Kotlin 介面的方法由 `SharedBridge/` 的型別實作也算，這時由共用模組呼叫
    @Test
    func entryFunctions_每個函式_都有測試呼叫() throws {
        // Given
        let summary = try interfaceSummary()
        let testSources = try bridgeTestSources()

        // When
        let functions = entryFunctions(in: summary)
        let untestedFunctions = untestedFunctions(
            functions,
            interfaceMethods: interfaceMethods(in: summary),
            in: testSources
        )

        // Then
        #expect(functions.contains { !$0.hasPrefix(".") }, "介面摘要沒有讀到進入點")
        #expect(functions.contains { $0.hasPrefix(".") }, "介面摘要沒有讀到方法")
        #expect(untestedFunctions == [])
    }

    // spectra-scenario: swift-export-interop / A bridge type reuses an app type name
    /// 驗證只有頂層宣告算短名稱，命名空間裡與套件模組的型別不算
    @Test
    func shortTypeNames_合成摘要_只取共用模組的頂層型別() {
        // Given
        let summary = """
            ## BuyLedgerShared

            public typealias LedgerOrder = ExportedKotlinPackages.shared.bridge.LedgerOrder
            public func makeOrder() -> ExportedKotlinPackages.shared.bridge.LedgerOrder
            extension ExportedKotlinPackages.shared.bridge {
                public final class LedgerOrder: KotlinRuntime.KotlinBase {
                }
            }

            ## BuyLedgerSharedCoreModel

            public final class Money: KotlinRuntime.KotlinBase {
            }
            extension ExportedKotlinPackages.shared.coremodel {
                public enum OrderStatus: Swift.CaseIterable {
                }
            }

            ## KotlinStdlib

            kotlin.time.Clock
            """
        let appSources = ["struct LedgerOrder {}\n// struct Money {}\nenum OrderStatus {}"]

        // When
        let sharedNames = shortTypeNames(in: summary)
        let appNames = appTypeNames(in: appSources)

        // Then
        #expect(sharedNames == ["LedgerOrder", "Money"])
        #expect(appNames == ["LedgerOrder", "OrderStatus"])
    }

    /// 驗證方法以 `.` 開頭列出，套件命名空間裡重複的靜態版本與產生器自己的方法不列入
    @Test
    func entryFunctions_合成摘要_列出進入點與方法() {
        // Given
        let summary = """
            ## BuyLedgerShared

            public func makeStore(id: Swift.String) -> ExportedKotlinPackages.shared.bridge.Store
            extension ExportedKotlinPackages.shared.bridge {
                public final class Store: KotlinRuntime.KotlinBase {
                    public var id: Swift.String { get }
                    public func close() -> Swift.Void
                    open func cancel() -> Swift.Void
                    public final func `default`() -> Swift.Void
                    public func copy(id: Swift.String) -> ExportedKotlinPackages.shared.bridge.Store
                    public func sealedType() -> ExportedKotlinPackages.shared.bridge.Store_SealedType
                }
                public static func makeStore(id: Swift.String) -> ExportedKotlinPackages.shared.bridge.Store
            }

            ## BuyLedgerSharedData

            extension ExportedKotlinPackages.shared.data {
                public final class Ledger: KotlinRuntime.KotlinBase {
                    public func `open`() async throws -> Swift.Bool
                }
            }

            ## KotlinStdlib

            public func load() -> Swift.String
            """

        // When
        let functions = entryFunctions(in: summary)

        // Then
        #expect(functions == ["makeStore", ".close", ".cancel", ".default", ".open"])
    }

    // spectra-scenario: swift-export-interop / Adding an entry function without a test
    // spectra-scenario: swift-export-interop / Adding a method to a bridge type without a test
    /// 驗證只在註解提到、只有宣告、名稱只有部分相同，或同名但屬於另一種呼叫的函式，都算沒有測試呼叫
    ///
    /// - Parameter source: 沒有呼叫 `openStore` 與 `.close` 的測試原始碼
    @Test(arguments: [
        "// openStore().close()",
        "func openStore() {}\nfunc close() {}",
        "reopenStore().closeAll()",
        "files.openStore()\nclose()",
    ])
    func untestedFunctions_沒有真正呼叫_列出函式(source: String) {
        // Given
        let functions = ["makeClock", "openStore", ".close"]
        let testSources = ["let clock = makeClock()", source]

        // When
        let untestedFunctions = untestedFunctions(functions, in: testSources)

        // Then
        #expect(untestedFunctions == ["openStore", ".close"])
    }

    /// 驗證直接呼叫，以及為了避開同名而寫出模組名稱的呼叫，都算有測試
    @Test
    func untestedFunctions_直接呼叫與限定模組_沒有遺漏() {
        // Given
        let functions = ["makeClock", "openStore", ".close"]
        let testSources = ["let clock = BuyLedgerShared.makeClock()", "openStore().close()"]

        // When
        let untestedFunctions = untestedFunctions(functions, in: testSources)

        // Then
        #expect(untestedFunctions == [])
    }

    // spectra-scenario: swift-export-interop / A Swift type implements an exported interface
    /// 驗證 Kotlin 介面的方法有 Swift 型別實作時算有測試，類別的方法只宣告同名函式仍算沒有
    @Test
    func untestedFunctions_Swift實作Kotlin介面_只有介面的方法不必呼叫() {
        // Given
        let summary = """
            ## BuyLedgerSharedData

            extension ExportedKotlinPackages.io.Hook where Self : ExportedKotlinPackages.io.__Hook {
                public func beginWrite() -> Swift.Int64
            }
            extension ExportedKotlinPackages.io {
                public protocol Hook: KotlinBase, ExportedKotlinPackages.io._Hook {
                    func beginWrite() -> Swift.Int64
                }
                public final class Ledger: KotlinRuntime.KotlinBase {
                    public func close() -> Swift.Void
                }
            }
            """
        let testSources = ["func beginWrite() -> Int64 { 1 }\nfunc close() {}"]

        // When
        let untestedFunctions = untestedFunctions(
            entryFunctions(in: summary),
            interfaceMethods: interfaceMethods(in: summary),
            in: testSources
        )

        // Then
        #expect(untestedFunctions == [".close"])
    }
}

// MARK: - Private Method

private extension SharedBridgeInterfaceTests {

    /// 讀取提交在 repo 的 Swift 介面摘要
    ///
    /// - Returns: 摘要全文
    /// - Throws: 檔案讀取失敗時丟出錯誤
    func interfaceSummary() throws -> String {
        let path = "../../shared/bridge/api/BuyLedgerShared.swift-api.txt"
        return try String(contentsOf: TestPaths.iosRoot.appending(path: path), encoding: .utf8)
    }

    /// 讀取目錄裡所有 Swift 檔
    ///
    /// - Parameter directory: 相對於 `apps/ios` 的目錄
    /// - Returns: 各檔案的內容
    /// - Throws: 目錄無法列舉或檔案讀取失敗時丟出錯誤
    func swiftSources(in directory: String) throws -> [String] {
        try swiftFiles(in: directory).map { try String(contentsOf: $0, encoding: .utf8) }
    }

    /// 讀取呼叫 `BuyLedgerShared` 的測試
    ///
    /// - Returns: 各檔案的內容
    /// - Throws: 目錄無法列舉或檔案讀取失敗時丟出錯誤
    /// - Note: `SwiftExport` 開頭的檔案測試的是驗證模組，裡面同名的呼叫 (例如 `cancel()`) 不算
    func bridgeTestSources() throws -> [String] {
        try swiftFiles(in: "BuyLedgerTests/SharedBridge")
            .filter { !$0.lastPathComponent.hasPrefix("SwiftExport") }
            .map { try String(contentsOf: $0, encoding: .utf8) }
    }

    /// 列出目錄裡所有 Swift 檔
    ///
    /// - Parameter directory: 相對於 `apps/ios` 的目錄
    /// - Returns: 各檔案的位置
    /// - Throws: 目錄無法列舉時丟出錯誤
    func swiftFiles(in directory: String) throws -> [URL] {
        let root = TestPaths.iosRoot.appending(path: directory)
        let enumerator = try #require(
            FileManager.default.enumerator(at: root, includingPropertiesForKeys: nil)
        )
        return enumerator.compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
    }

    /// 找出 Swift 不必寫命名空間就能使用的共用型別
    ///
    /// - Parameter summary: 介面摘要
    /// - Returns: `BuyLedgerShared` 開頭的模組在頂層宣告的型別名稱
    func shortTypeNames(in summary: String) -> Set<String> {
        let declarations = sections(of: summary)
            .filter { $0.module.hasPrefix("BuyLedgerShared") }
            .map(\.declarations)
        return typeNames(in: declarations)
    }

    /// 找出 App 在檔案頂層宣告的型別
    ///
    /// - Parameter sources: App 的原始碼
    /// - Returns: 型別名稱
    func appTypeNames(in sources: [String]) -> Set<String> {
        typeNames(in: sources.map(DependencyConventionLexing.blankedCommentsAndStrings(in:)))
    }

    /// 找出 `BuyLedgerShared` 開頭的模組的頂層函式，以及型別的方法
    ///
    /// - Parameter summary: 介面摘要
    /// - Returns: 函式名稱，依摘要的順序；方法以 `.` 開頭
    func entryFunctions(in summary: String) -> [String] {
        let generatedMethods: Set = [".copy", ".sealedType"]
        let declaration = /^( *)(?:open|public)(?: final)? func `?(\w+)`?\(/
            .anchorsMatchLineEndings()
        return sections(of: summary)
            .filter { $0.module.hasPrefix("BuyLedgerShared") }
            .flatMap { section in
                section.declarations
                    .matches(of: declaration)
                    .map { ($0.output.1.isEmpty ? "" : ".") + $0.output.2 }
            }
            .filter { !generatedMethods.contains($0) }
    }

    /// 找出 Kotlin 介面要求實作的方法，產生的摘要裡只有它們沒有寫存取層級
    ///
    /// - Parameter summary: 介面摘要
    /// - Returns: 以 `.` 開頭的方法名稱
    func interfaceMethods(in summary: String) -> Set<String> {
        let requirement = /^ +func `?(\w+)`?\(/.anchorsMatchLineEndings()
        return Set(summary.matches(of: requirement).map { ".\($0.output.1)" })
    }

    /// 找出沒有任何測試呼叫的函式
    ///
    /// - Parameters:
    ///   - functions: 要檢查的函式名稱；方法以 `.` 開頭
    ///   - interfaceMethods: 測試的型別有實作就不必呼叫的方法
    ///   - sources: 測試的原始碼
    /// - Returns: 沒有呼叫的函式名稱，維持原本的順序
    func untestedFunctions(
        _ functions: [String],
        interfaceMethods: Set<String> = [],
        in sources: [String]
    ) -> [String] {
        let mentions = sources
            .map(DependencyConventionLexing.blankedCommentsAndStrings(in:))
            .map { $0.replacing("BuyLedgerShared.", with: "") }
            .flatMap { $0.matches(of: /(func )?(\.?)`?(\w+)`?\(/) }
        let calledNames = mentions
            .filter { $0.output.1 == nil }
            .map { "\($0.output.2)\($0.output.3)" }
        let implementedMethods = mentions
            .filter { $0.output.1 != nil }
            .map { ".\($0.output.3)" }
        let testedNames = Set(calledNames).union(interfaceMethods.intersection(implementedMethods))
        return functions.filter { !testedNames.contains($0) }
    }

    /// 把介面摘要拆成各模組的宣告
    ///
    /// - Parameter summary: 介面摘要
    /// - Returns: 模組名稱與它的宣告
    func sections(of summary: String) -> [(module: String, declarations: String)] {
        "\n\(summary)".split(separator: "\n## ").map { section in
            let lines = section.split(separator: "\n", maxSplits: 1)
            return (String(lines.first ?? ""), String(lines.dropFirst().first ?? ""))
        }
    }

    /// 找出沒有縮排的型別宣告
    ///
    /// - Parameter sources: 不含註解的宣告
    /// - Returns: 型別名稱
    func typeNames(in sources: [String]) -> Set<String> {
        let declaration = /^(?:@?\w+(?:\([^)\n]*\))? )*(?:actor|class|enum|protocol|struct|typealias) (\w+)/
            .anchorsMatchLineEndings()
        return Set(sources.flatMap { $0.matches(of: declaration).map { String($0.output.1) } })
    }
}
