//
//  LayerBoundaryScanner.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/3.
//

import Foundation

/// 掃描功能、核心與共用模組之間的分層邊界
struct LayerBoundaryScanner {

    // MARK: - Properties

    /// 掃描範圍的原始碼，App 正式原始碼或測試自備的目錄
    let sources: SwiftSourceSnapshot<StrippedSwiftSource>

    // MARK: - Init

    /// 以指定的掃描範圍建立
    ///
    /// - Parameter sources: 已移除註解與字串的原始碼
    init(sources: SwiftSourceSnapshot<StrippedSwiftSource>) {
        self.sources = sources
    }
}

// MARK: - Nested Types

extension LayerBoundaryScanner {

    /// 記錄掃描命中的檔案、行號與違規名稱
    struct Violation {

        /// 相對於掃描範圍根目錄的檔案路徑
        let file: String

        /// 命中所在的行號，從 1 開始
        let line: Int

        /// 命中的識別字或規則文字
        let reference: String
    }
}

// MARK: - Computed Properties

extension LayerBoundaryScanner {

    /// 功能層頂層宣告的擷取目錄
    var featuresRoot: URL {
        sources.root.appending(path: "Features")
    }

    /// 領域層的分層守門目錄
    var coreDomainRoot: URL {
        sources.root.appending(path: "Core/Domain")
    }

    /// 自訂格式樣式的分層守門目錄
    var coreFormatterRoot: URL {
        sources.root.appending(path: "Core/Formatters")
    }
}

// MARK: - Internal Method

extension LayerBoundaryScanner {

    /// 掃描功能層原始檔，取得可對外使用的頂層宣告名稱
    ///
    /// - Returns: 功能層頂層宣告名稱
    /// - Throws: 正規表示式建立失敗時丟出錯誤
    func featureTopLevelDeclarationNames() throws -> Set<String> {
        try topLevelDeclarationNames(under: "Features")
    }

    /// 掃描指定目錄，找出引用候選名稱的位置
    ///
    /// - Parameters:
    ///   - candidateNames: 要比對的候選名稱集合
    ///   - paths: 相對於掃描範圍根目錄的子目錄
    /// - Returns: 依檔名與行號排序的違規位置
    /// - Throws: 正規表示式建立失敗時丟出錯誤
    func findViolations(
        candidateNames: Set<String>,
        under paths: [String]
    ) throws -> [Violation] {
        guard !candidateNames.isEmpty else {
            return []
        }

        let alternation = candidateNames.sorted()
            .map(NSRegularExpression.escapedPattern(for:))
            .joined(separator: "|")
        let pattern = try NSRegularExpression(pattern: #"\b(?:"# + alternation + #")\b"#)

        var violations: [Violation] = []

        for path in paths {
            for file in sources.subdirectory(path).files {
                for (index, stripped) in file.processed.lines.enumerated() {
                    guard let matchedName = firstMatch(pattern, in: stripped) else {
                        continue
                    }

                    violations.append(
                        Violation(
                            file: "\(path)/\(file.relativePath)",
                            line: index + 1,
                            reference: matchedName
                        )
                    )
                }
            }
        }

        return violations.sorted { lhs, rhs in
            (lhs.file, lhs.line) < (rhs.file, rhs.line)
        }
    }

    /// 掃描領域目錄下全部 Swift 檔案的頂層宣告名稱
    ///
    /// - Returns: 領域層頂層宣告名稱
    /// - Throws: 正規表示式建立失敗時丟出錯誤
    func coreDomainTopLevelDeclarationNames() throws -> Set<String> {
        try topLevelDeclarationNames(under: "Core/Domain")
    }

    /// 掃描共用 Store 宿主目錄下全部 Swift 檔案的頂層宣告名稱
    ///
    /// - Returns: 宿主目錄的頂層宣告名稱
    /// - Throws: 正規表示式建立失敗時丟出錯誤
    func sharedStoreTopLevelDeclarationNames() throws -> Set<String> {
        try topLevelDeclarationNames(under: "Shared/SharedStore")
    }

    /// 掃描自訂格式樣式目錄下全部 Swift 檔案的頂層宣告名稱，也就是樣式型別名
    ///
    /// - Returns: 格式樣式頂層宣告名稱
    /// - Throws: 正規表示式建立失敗時丟出錯誤
    func coreFormatterTopLevelDeclarationNames() throws -> Set<String> {
        try topLevelDeclarationNames(under: "Core/Formatters")
    }

    /// 掃描格式樣式目錄與系統樣式擴充檔，取得 `extension FormatStyle` 區塊內的便利存取子名稱
    ///
    /// - Returns: 區塊內 `static func` 與 `static var` 的名稱，不論該區塊有沒有 `where` 條件
    /// - Throws: 找不到系統樣式擴充檔或正規表示式建立失敗時丟出錯誤
    func formatStyleAccessorNames() throws -> Set<String> {
        let extensionPath = "Core/Extensions/FormatStyle+Extensions.swift"
        guard let extensionFile = sources.files.first(where: {
            $0.relativePath == extensionPath
        }) else {
            throw SwiftSourceError.fileNotFound(path: extensionPath)
        }

        let formatterFiles = sources.files.filter {
            $0.relativePath.hasPrefix("Core/Formatters/")
        }
        return try formatStyleAccessorNames(in: formatterFiles + [extensionFile])
    }

    /// 掃描各功能 `Presentation/Formatting/` 的原始檔，取得 `extension FormatStyle` 區塊內的便利存取子名稱
    ///
    /// - Returns: 功能層自訂格式樣式的便利存取子名稱
    /// - Throws: 正規表示式建立失敗時丟出錯誤
    /// - Note: 存取子不必寫出型別名就能使用 (例如 `.goalProgress(...)`)，只比對頂層宣告會漏掉核心與共用層對功能樣式的依賴
    func featureFormatStyleAccessorNames() throws -> Set<String> {
        let files = sources.files.filter {
            $0.relativePath.hasPrefix("Features/")
                && $0.url.path.contains("/Presentation/Formatting/")
        }
        return try formatStyleAccessorNames(in: files)
    }
}

// MARK: - Private Method

private extension LayerBoundaryScanner {

    /// 型別、別名、函式與變數的宣告擷取規則，依序套用
    ///
    /// - Throws: 任一正規表示式建立失敗時丟出錯誤
    var declarationPatterns: [NSRegularExpression] {
        get throws {
            // 頂層宣告前允許的屬性標記與存取修飾詞
            let modifierPrefix = #"^(?:@\w+(?:\([^)]*\))?\s+|"#
                + #"(?:public|internal|package|private|fileprivate|open|final)\s+)*"#
            let declarations = [
                // 型別宣告
                #"(?:struct|class|enum|actor|protocol)\s+([A-Za-z_][A-Za-z0-9_]*)"#,
                // 型別別名
                #"typealias\s+([A-Za-z_][A-Za-z0-9_]*)"#,
                // 檔案層級函式，包含 `static func`
                #"(?:static\s+)?func\s+([A-Za-z_][A-Za-z0-9_]*)"#,
                // 檔案層級常數與變數，包含 `static let` 與 `static var`
                #"(?:static\s+)?(?:let|var)\s+([A-Za-z_][A-Za-z0-9_]*)"#,
            ]
            return try declarations.map {
                try NSRegularExpression(pattern: modifierPrefix + $0)
            }
        }
    }

    /// 掃描指定子目錄下全部 Swift 檔案的頂層宣告名稱
    ///
    /// - Parameter path: 相對於掃描範圍根目錄的子目錄
    /// - Returns: 頂層宣告名稱
    /// - Throws: 正規表示式建立失敗時丟出錯誤
    func topLevelDeclarationNames(under path: String) throws -> Set<String> {
        var names = Set<String>()
        let patterns = try declarationPatterns
        // 不納入對外宣告清單的存取修飾詞
        let exclusionPattern = try NSRegularExpression(pattern: #"\b(?:private|fileprivate)\b"#)

        for file in sources.subdirectory(path).files {
            for stripped in file.processed.lines {
                names.formUnion(
                    topLevelDeclarationNames(
                        in: stripped,
                        patterns: patterns,
                        exclusionPattern: exclusionPattern
                    )
                )
            }
        }

        return names
    }

    /// 從已移除註解與字串的行取得可對外使用的頂層宣告名稱
    ///
    /// - Parameters:
    ///   - strippedLine: 已移除註解與字串內容的程式碼行
    ///   - patterns: 依序嘗試的宣告比對規則
    ///   - exclusionPattern: 用來排除私有宣告的比對規則
    /// - Returns: 命中的頂層宣告名稱
    func topLevelDeclarationNames(
        in strippedLine: String,
        patterns: [NSRegularExpression],
        exclusionPattern: NSRegularExpression
    ) -> [String] {
        let range = NSRange(strippedLine.startIndex..<strippedLine.endIndex, in: strippedLine)
        var results: [String] = []

        for pattern in patterns {
            guard let match = pattern.firstMatch(in: strippedLine, range: range),
                  let matchRange = Range(match.range(at: 0), in: strippedLine),
                  let nameRange = Range(match.range(at: 1), in: strippedLine) else {
                continue
            }
            let matchedPrefix = String(strippedLine[matchRange])
            guard firstMatch(exclusionPattern, in: matchedPrefix) == nil else {
                continue
            }
            results.append(String(strippedLine[nameRange]))
        }

        return results
    }

    /// 取得樣式在文字中的第一個命中內容
    ///
    /// - Parameters:
    ///   - pattern: 要比對的正規表示式
    ///   - text: 已移除註解與字串內容的程式碼
    /// - Returns: 第一個符合的字串；沒有命中時回傳 `nil`
    func firstMatch(_ pattern: NSRegularExpression, in text: String) -> String? {
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let result = pattern.firstMatch(in: text, range: range),
              let matchRange = Range(result.range, in: text) else {
            return nil
        }
        return String(text[matchRange])
    }

    /// 取得指定檔案內 `extension FormatStyle` 區塊的便利存取子名稱
    ///
    /// - Parameter files: 要掃描的原始檔
    /// - Returns: 區塊第一層的 `static func` 與 `static var` 名稱
    /// - Throws: 正規表示式建立失敗時丟出錯誤
    func formatStyleAccessorNames(
        in files: [SwiftSourceSnapshot<StrippedSwiftSource>.File]
    ) throws -> Set<String> {
        var names = Set<String>()
        // `extension FormatStyle` 區塊開頭，有沒有 `where` 條件都算
        let extensionPattern = try NSRegularExpression(
            pattern: #"^\s*extension\s+FormatStyle\b"#
        )
        // `static func` 或 `static var` 宣告的名稱
        let accessorPattern = try NSRegularExpression(
            pattern: #"\bstatic\s+(?:func|var)\s+([A-Za-z_][A-Za-z0-9_]*)"#
        )

        for file in files {
            var braceDepth = 0
            // 目前所在 `extension FormatStyle` 區塊內的括號深度；不在區塊內為 `nil`
            var blockDepth: Int?

            for line in file.processed.lines {
                let opens = line.filter { $0 == "{" }.count
                let closes = line.filter { $0 == "}" }.count

                if blockDepth == nil, firstMatch(extensionPattern, in: line) != nil {
                    braceDepth += opens - closes
                    blockDepth = opens > closes ? braceDepth : nil
                    continue
                }
                if braceDepth == blockDepth, let name = firstCapture(accessorPattern, in: line) {
                    names.insert(name)
                }
                braceDepth += opens - closes
                if let depth = blockDepth, braceDepth < depth {
                    blockDepth = nil
                }
            }
        }

        return names
    }

    /// 取得樣式在文字中第一個命中的第一個擷取群組
    ///
    /// - Parameters:
    ///   - pattern: 含擷取群組的正規表示式
    ///   - text: 已移除註解與字串內容的程式碼
    /// - Returns: 第一個擷取群組的內容；沒有命中時回傳 `nil`
    func firstCapture(_ pattern: NSRegularExpression, in text: String) -> String? {
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let result = pattern.firstMatch(in: text, range: range),
              let captureRange = Range(result.range(at: 1), in: text) else {
            return nil
        }
        return String(text[captureRange])
    }
}
