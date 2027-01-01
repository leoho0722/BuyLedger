//
//  LayerBoundaryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/8/1.
//

import Foundation
import Testing

/// `LayerBoundaryScanner` 的單元測試，守住功能、核心與共用模組之間的分層邊界
struct LayerBoundaryTests {

    /// 驗證各正式原始碼目錄至少含 15 個檔案，避免其他分層守門因掃描不足而空轉通過
    ///
    /// - Parameter scenario: 掃描根目錄與失敗訊息所用的目錄名稱
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test(arguments: [
        ProductionDirectoryCase(path: "Features", name: "功能層"),
        ProductionDirectoryCase(path: "Core", name: "核心層"),
        ProductionDirectoryCase(path: "Shared", name: "共用層"),
    ])
    func subdirectory_各正式原始碼目錄_取得足量檔案(scenario: ProductionDirectoryCase) throws {
        // Given
        let minimumFileCount = 15
        let sources = try GuardSourceSnapshots.strippedApp.get()

        // When
        let directory = sources.subdirectory(scenario.path)

        // Then
        #expect(
            directory.files.count >= minimumFileCount,
            "\(scenario.name)檔案掃描數量不足：\(directory.root.path)"
        )
    }

    /// 驗證功能層至少提供 30 個頂層宣告，避免其他分層守門因宣告不足而空轉通過
    ///
    /// - Throws: 目錄、原始檔讀取或正規表示式建立失敗時丟出錯誤
    @Test
    func featureTopLevelDeclarationNames_功能目錄_取得足量宣告() throws {
        // Given
        let minimumDeclarationCount = 30
        let scanner = try makeProductionScanner()

        // When
        let names = try scanner.featureTopLevelDeclarationNames()

        // Then
        #expect(names.count >= minimumDeclarationCount, "功能層頂層宣告掃描數量不足")
    }

    // spectra-scenario: app-layer-boundaries / A Core service does not name a feature type
    // spectra-scenario: app-layer-boundaries / A Core domain type does not read a feature-owned table
    /// 驗證核心與共用目錄不引用功能層的頂層宣告，也不使用功能層格式樣式的便利存取子
    ///
    /// - Throws: 目錄、原始檔讀取或正規表示式建立失敗時丟出錯誤
    @Test
    func findViolations_核心與共用目錄_不引用功能型別() throws {
        // Given
        let scanner = try makeProductionScanner()
        let names = try scanner.featureTopLevelDeclarationNames()
            .union(scanner.featureFormatStyleAccessorNames())
        let paths = ["Core", "Shared"]

        // When
        let violations = try scanner.findViolations(
            candidateNames: names,
            under: paths
        )

        // Then
        #expect(violations.isEmpty, "核心與共用層不得引用功能層：\(describe(violations))")
    }

    // spectra-scenario: app-layer-boundaries / The UI test harness lives outside Core
    /// 驗證以測試替身組出平台物件的 UI 測試組裝只宣告在 App 層
    ///
    /// - Throws: 目錄或原始檔讀取失敗時丟出錯誤
    @Test
    func strippedSources_UI測試的組裝_宣告在App層() throws {
        // Given
        let sources = try GuardSourceSnapshots.strippedApp.get()

        // When
        let files = sources.strippedSources
            .filter { $0.value.contains(/(?:struct|class|enum|actor)\s+BLUITestHarness\b/) }
            .keys

        // Then
        #expect(Array(files) == ["App/Testing/BLUITestHarness.swift"])
    }

    // spectra-scenario: app-layer-boundaries / Symbol references in documentation are not violations
    /// 驗證只在文件註解提到候選型別名的檔案不回報，程式碼引用同一個名稱時回報所在的行號
    ///
    /// - Throws: 暫存目錄無法建立，或原始檔讀寫、正規表示式建立失敗時丟出錯誤
    @Test
    func findViolations_文件註解提到型別名_只回報程式碼引用() throws {
        // Given
        let root = FileManager.default.temporaryDirectory.appending(
            path: "LayerBoundary-\(UUID().uuidString)",
            directoryHint: .isDirectory
        )
        let documentedRoot = root.appending(path: "Documented", directoryHint: .isDirectory)
        let referencingRoot = root.appending(path: "Referencing", directoryHint: .isDirectory)
        for directory in [documentedRoot, referencingRoot] {
            try FileManager.default.createDirectory(
                at: directory,
                withIntermediateDirectories: true
            )
        }
        defer { try? FileManager.default.removeItem(at: root) }  // 暫存目錄清不掉不影響結果
        try """
            /// 供 `OrderRowView` 顯示的內容
            /** 欄位順序與 `OrderRowView` 相同 */
            struct RowContent {}
            """.write(
                to: documentedRoot.appending(path: "RowContent.swift"),
                atomically: true,
                encoding: .utf8
            )
        try """
            /// 供 `OrderRowView` 顯示的內容
            let rowType = OrderRowView.self
            """.write(
                to: referencingRoot.appending(path: "RowReference.swift"),
                atomically: true,
                encoding: .utf8
            )
        let names: Set<String> = ["OrderRowView"]
        let scanner = LayerBoundaryScanner(
            sources: try SwiftSourceSnapshot(root: root, process: StrippedSwiftSource.init)
        )

        // When
        let documented = try scanner.findViolations(
            candidateNames: names,
            under: ["Documented"]
        )
        let referenced = try scanner.findViolations(
            candidateNames: names,
            under: ["Referencing"]
        )

        // Then
        #expect(documented.isEmpty, "文件註解不建立依賴：\(describe(documented))")
        #expect(
            referenced.map { URL(filePath: $0.file).lastPathComponent } == ["RowReference.swift"]
        )
        #expect(referenced.map(\.line) == [2])
        #expect(referenced.map(\.reference) == ["OrderRowView"])
    }

    // spectra-scenario: app-layer-boundaries / Every domain file is part of the scanned inventory
    // spectra-scenario: app-layer-boundaries / Every domain file is part of the scanned inventory / file names map to inventory entries
    /// 驗證領域目錄的宣告清單收錄每個檔名對應的型別，並包含 spec 指定的錨點型別
    ///
    /// - Throws: 目錄列舉、正規表示式建立或原始檔讀取失敗時丟出錯誤
    /// - Note: 預期名稱自行列檔，不沿用掃描端的列檔結果，掃描少收檔案時測試會轉紅
    @Test
    func coreDomainTopLevelDeclarationNames_領域目錄_收錄每個檔名對應的型別() throws {
        // Given
        let scanner = try makeProductionScanner()
        let domainRoot = scanner.coreDomainRoot
        let relativePaths = try #require(FileManager.default.subpaths(atPath: domainRoot.path))
        let expectedNames = Set(
            relativePaths
                .map { URL(fileURLWithPath: $0) }
                .filter { $0.pathExtension == "swift" && !$0.lastPathComponent.contains("+") }
                .map { $0.deletingPathExtension().lastPathComponent }
        )
        let anchorNames: Set<String> = [
            "LedgerCustomer",
            "LedgerOrder",
            "OrderStatus",
            "PaymentMethodFlags",
        ]

        // When
        let names = try scanner.coreDomainTopLevelDeclarationNames()
        let missingNames = expectedNames.subtracting(names)
        let missingAnchors = anchorNames.subtracting(names)

        // Then
        #expect(!expectedNames.isEmpty, "領域目錄沒有可推導的檔名")
        #expect(
            missingNames.isEmpty,
            "領域目錄掃描遺漏檔名對應的型別：\(missingNames.sorted().joined(separator: "、"))；檔名需與頂層型別同名，extension 檔以 + 命名"
        )
        #expect(
            missingAnchors.isEmpty,
            "領域目錄掃描遺漏錨點型別：\(missingAnchors.sorted().joined(separator: "、"))"
        )
    }

    // spectra-scenario: app-layer-boundaries / A design system component does not name a domain type
    // spectra-scenario: app-layer-boundaries / A domain-to-visual mapping lives with its domain type
    /// 驗證設計系統不引用核心領域型別
    ///
    /// - Throws: 目錄、原始檔讀取或正規表示式建立失敗時丟出錯誤
    /// - Note: 設計系統只能接收原始值或自身宣告的型別
    @Test
    func findViolations_設計系統目錄_不引用領域型別() throws {
        // Given
        let scanner = try makeProductionScanner()
        let domainNames = try scanner.coreDomainTopLevelDeclarationNames()

        // When
        let violations = try scanner.findViolations(
            candidateNames: domainNames,
            under: ["Shared/DesignSystem"]
        )

        // Then
        #expect(violations.isEmpty, "設計系統不得引用核心領域型別：\(describe(violations))")
    }

    /// 驗證格式樣式目錄的頂層宣告收錄每個檔名對應的型別
    ///
    /// - Throws: 目錄列舉、正規表示式建立或原始檔讀取失敗時丟出錯誤
    /// - Note: 預期名稱自行由檔名推導，不沿用掃描端的列檔結果，掃描少收檔案時測試會轉紅
    @Test
    func coreFormatterTopLevelDeclarationNames_格式樣式目錄_收錄每個檔名對應的型別() throws {
        // Given
        let scanner = try makeProductionScanner()
        let expectedTypeNames = try formatterTypeNames(under: scanner.coreFormatterRoot)

        // When
        let typeNames = try scanner.coreFormatterTopLevelDeclarationNames()
        let missingTypeNames = expectedTypeNames.subtracting(typeNames)

        // Then
        #expect(!expectedTypeNames.isEmpty, "格式樣式目錄沒有可推導的檔名")
        #expect(
            missingTypeNames.isEmpty,
            "格式樣式目錄掃描遺漏型別：\(missingTypeNames.sorted().joined(separator: "、"))；樣式檔需與型別同名"
        )
    }

    /// 驗證格式樣式目錄與系統樣式擴充檔收錄每個樣式宣告的便利存取子，並包含系統樣式的兩個存取子
    ///
    /// - Throws: 目錄列舉、正規表示式建立或原始檔讀取失敗時丟出錯誤
    /// - Note: 預期名稱自行由檔名推導，不沿用掃描端的列檔結果，掃描少收檔案或區塊時測試會轉紅
    @Test
    func formatStyleAccessorNames_格式樣式目錄與擴充檔_收錄各樣式與兩個系統樣式的存取子() throws {
        // Given
        let scanner = try makeProductionScanner()
        let styleAccessorNames = try declaredAccessorNames(under: scanner.coreFormatterRoot)
        let expectedAccessorNames = styleAccessorNames.union(["twd", "percentUpToOneFractionDigit"])

        // When
        let accessorNames = try scanner.formatStyleAccessorNames()
        let missingAccessorNames = expectedAccessorNames.subtracting(accessorNames)

        // Then
        #expect(!styleAccessorNames.isEmpty, "格式樣式目錄沒有宣告便利存取子的樣式")
        #expect(
            missingAccessorNames.isEmpty,
            "格式樣式便利存取子掃描遺漏：\(missingAccessorNames.sorted().joined(separator: "、"))；樣式型別需以 FormatStyle 結尾"
        )
    }

    /// 驗證各功能 `Presentation/Formatting/` 的自訂格式樣式宣告的便利存取子都有收錄
    ///
    /// - Throws: 目錄列舉、正規表示式建立或原始檔讀取失敗時丟出錯誤
    /// - Note: 預期名稱自行由檔名推導，不沿用掃描端的列檔結果，掃描少收檔案或區塊時測試會轉紅
    @Test
    func featureFormatStyleAccessorNames_功能格式樣式目錄_收錄各樣式的存取子() throws {
        // Given
        let scanner = try makeProductionScanner()
        let expectedAccessorNames = try declaredAccessorNames(under: scanner.featuresRoot) {
            $0.contains("Presentation/Formatting/") && $0.hasSuffix("FormatStyle.swift")
        }

        // When
        let accessorNames = try scanner.featureFormatStyleAccessorNames()
        let missingAccessorNames = expectedAccessorNames.subtracting(accessorNames)

        // Then
        #expect(!expectedAccessorNames.isEmpty, "功能層沒有宣告便利存取子的樣式")
        #expect(
            missingAccessorNames.isEmpty,
            "功能格式樣式便利存取子掃描遺漏：\(missingAccessorNames.sorted().joined(separator: "、"))；存取子需以型別名去掉 FormatStyle 的小駝峰命名"
        )
    }

    /// 驗證 `FormatStyle` 的便利存取子只宣告在上面兩個測試會掃描的位置
    ///
    /// - Throws: 目錄列舉或原始檔讀取失敗時丟出錯誤
    /// - Note: 存取子的使用處不寫型別名，宣告在其他位置時，分層的掃描認不出它來自哪一層
    @Test
    func formatStyleExtensions_正式原始碼_只宣告在格式樣式的位置() throws {
        // Given
        let files = try GuardSourceSnapshots.strippedApp.get().files

        // When
        let paths = files
            .filter { file in
                file.processed.lines.contains { $0.contains("extension FormatStyle") }
            }
            .map(\.relativePath)
        let misplacedPaths = paths.filter { path in
            let isCoreStyle = path.hasPrefix("Core/Formatters/")
            let isSystemStyle = path == "Core/Extensions/FormatStyle+Extensions.swift"
            let isFeatureStyle = path.hasPrefix("Features/")
                && path.contains("/Presentation/Formatting/")
            return !(isCoreStyle || isSystemStyle || isFeatureStyle)
        }

        // Then
        #expect(!paths.isEmpty, "正式原始碼沒有 FormatStyle 的便利存取子")
        #expect(
            misplacedPaths.isEmpty,
            "FormatStyle 的便利存取子放錯位置：\(misplacedPaths.joined(separator: "、"))"
        )
    }

    /// 驗證設計系統不使用 `Core/Formatters` 的樣式型別，也不使用 `FormatStyle` 的便利存取子
    ///
    /// - Throws: 目錄、原始檔讀取或正規表示式建立失敗時丟出錯誤
    /// - Note: 設計系統日後可能抽成獨立 package，不能依賴 Core，格式化一律在元件內寫完整的系統樣式鏈
    @Test
    func findViolations_設計系統目錄_不使用核心格式樣式與存取子() throws {
        // Given
        let scanner = try makeProductionScanner()
        let styleNames = try scanner.coreFormatterTopLevelDeclarationNames()
        let accessorNames = try scanner.formatStyleAccessorNames()

        // When
        let violations = try scanner.findViolations(
            candidateNames: styleNames.union(accessorNames),
            under: ["Shared/DesignSystem"]
        )

        // Then
        #expect(
            violations.isEmpty,
            "設計系統不得使用 Core 的格式樣式與存取子：\(describe(violations))"
        )
    }
}

// MARK: - Nested Types

extension LayerBoundaryTests {

    /// 正式原始碼目錄的掃描輸入與診斷名稱
    struct ProductionDirectoryCase: Sendable {

        /// 要掃描的子目錄，相對於 App 正式原始碼根目錄
        let path: String

        /// 失敗訊息中的目錄名稱
        let name: String
    }
}

// MARK: - Private Method

private extension LayerBoundaryTests {

    /// 建立掃描 App 正式原始碼的掃描器
    ///
    /// - Returns: 分層邊界掃描器
    /// - Throws: 正式原始碼讀取失敗時丟出錯誤
    func makeProductionScanner() throws -> LayerBoundaryScanner {
        LayerBoundaryScanner(sources: try GuardSourceSnapshots.strippedApp.get())
    }

    /// 把違規清單格式化為附帶檔名與行號的說明
    ///
    /// - Parameter violations: 掃描命中的違規位置
    /// - Returns: 以頓號分隔的違規說明
    func describe(_ violations: [LayerBoundaryScanner.Violation]) -> String {
        violations.map { "\($0.file):\($0.line) (\($0.reference))" }.joined(separator: "、")
    }

    /// 由 `Core/Formatters` 的檔名推導樣式型別名稱，檔名即型別名
    ///
    /// - Parameter formatterRoot: 格式樣式目錄
    /// - Returns: 目錄下每個 Swift 檔的檔名，不含副檔名
    /// - Throws: 目錄列舉失敗時由 `#require` 丟出測試錯誤
    func formatterTypeNames(under formatterRoot: URL) throws -> Set<String> {
        let relativePaths = try #require(FileManager.default.subpaths(atPath: formatterRoot.path))
        return Set(
            relativePaths
                .map { URL(fileURLWithPath: $0) }
                .filter { $0.pathExtension == "swift" }
                .map { $0.deletingPathExtension().lastPathComponent }
        )
    }

    /// 由檔名推導便利存取子的名稱，只看檔案內有 `extension FormatStyle` 的樣式
    ///
    /// - Parameters:
    ///   - root: 要列舉的目錄
    ///   - isIncluded: 依相對路徑決定是否列入
    /// - Returns: 型別名去掉 `FormatStyle` 的小駝峰名稱
    /// - Throws: 目錄列舉失敗時由 `#require` 丟出測試錯誤，讀取檔案失敗時丟出錯誤
    /// - Note: 沒有存取子的樣式在使用處都寫出型別名，由頂層宣告的掃描涵蓋
    func declaredAccessorNames(
        under root: URL,
        isIncluded: (String) -> Bool = { $0.hasSuffix(".swift") }
    ) throws -> Set<String> {
        let relativePaths = try #require(FileManager.default.subpaths(atPath: root.path))
        let fileURLs = try relativePaths
            .filter(isIncluded)
            .map { root.appending(path: $0) }
            .filter {
                try String(contentsOf: $0, encoding: .utf8).contains("extension FormatStyle")
            }
        return Set(
            fileURLs.map { fileURL in
                let typeName = fileURL.deletingPathExtension().lastPathComponent
                let stem = typeName.replacing("FormatStyle", with: "")
                return stem.prefix(1).lowercased() + stem.dropFirst()
            }
        )
    }
}
