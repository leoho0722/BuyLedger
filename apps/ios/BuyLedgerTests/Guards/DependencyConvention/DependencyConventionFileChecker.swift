//
//  DependencyConventionFileChecker.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/28.
//

import Foundation

/// 依賴規範對單一檔案的規則判斷與違規組裝
struct DependencyConventionFileChecker {

    // MARK: - Properties

    /// 要檢查的原始碼檔
    let file: DependencyScanFile

    /// 註解與字串換成空格後的原始碼
    private let source: String

    /// 唯一可以讀取系統值的檔案，相對於 App 正式程式碼的根目錄
    private let compositionRootPath = "App/AppPlatform.swift"

    // MARK: - Init

    /// 以要檢查的原始碼檔建立
    ///
    /// - Parameter file: 要檢查的 Swift 原始碼
    init(file: DependencyScanFile) {
        self.file = file
        source = file.blankedContents
    }
}

// MARK: - Internal Method

extension DependencyConventionFileChecker {

    /// 執行單一依賴規則檢查，供掃描入口使用
    ///
    /// - Parameter rule: 要套用的依賴規則
    /// - Returns: 此檔案適用的子規則與違規；規則不適用此檔案時回傳 `nil`
    func result(of rule: DependencyScanRule) -> DependencyFileScanResult? {
        switch rule {
        case .removedFramework:
            return DependencyFileScanResult(
                applicableSubrules: [],
                violations: removedFrameworkViolations()
            )

        case .featureBoundary:
            let subrules = featureBoundarySubrules()
            guard !subrules.isEmpty else {
                return nil
            }
            return DependencyFileScanResult(
                applicableSubrules: subrules,
                violations: featureBoundaryViolations(for: subrules)
            )

        case .sharedContainer:
            return DependencyFileScanResult(
                applicableSubrules: [],
                violations: sharedContainerViolations()
            )

        case .appModelContainer:
            guard file.sourceTree == .production else {
                return nil
            }
            return DependencyFileScanResult(
                applicableSubrules: [],
                violations: appModelContainerViolations()
            )

        case .systemValue:
            guard file.sourceTree != .uiTests else {
                return nil
            }
            return DependencyFileScanResult(
                applicableSubrules: [],
                violations: systemValueViolations()
            )
        }
    }

    /// 套用多條依賴規則
    ///
    /// - Parameter rules: 要套用的依賴規則
    /// - Returns: 依行號排序的違規清單
    func violations(of rules: [DependencyScanRule]) -> [DependencyScanViolation] {
        rules
            .flatMap { result(of: $0)?.violations ?? [] }
            .sorted { $0.line < $1.line }
    }
}

// MARK: - Private Method

private extension DependencyConventionFileChecker {

    /// 檔名是否為大寫開頭、以 Service 結尾且可帶分類的 Swift 檔名
    var isServiceFilename: Bool {
        let filename = URL(fileURLWithPath: file.relativePath).lastPathComponent
        let matches = DependencyConventionMatching.matches(
            #"^[A-Z]\w*Service(\+\w+)?\.swift$"#,
            in: filename
        )
        return !matches.isEmpty
    }

    /// 找出匯入或引用已移除套件的位置
    ///
    /// - Returns: 匯入 `Dependencies` 的模組，或出現 `ComposableArchitecture` 的違規
    /// - Note: 巢狀型別也會命名為 `Dependencies`，所以只有匯入宣告算違規
    func removedFrameworkViolations() -> [DependencyScanViolation] {
        let patterns = [
            #"\bComposableArchitecture\b"#,
            #"\bimport\s+(?:(?:struct|class|enum|protocol|typealias|func|let|var)\s+)?Dependencies(?:Macros|TestSupport|TestObserver)?\b"#,
        ]
        return patterns.flatMap { pattern in
            DependencyConventionMatching.matches(pattern, in: source).map {
                violation(range: $0.range, reason: "不得使用已移除的套件，依賴由 init 傳入")
            }
        }
    }

    /// 建立含檔案、行號及引用內容的違規
    ///
    /// - Parameters:
    ///   - range: 命中在已清空非程式碼文字原始碼中的位置
    ///   - reason: 規則判定違規的原因
    /// - Returns: 可呈現在掃描失敗診斷中的單筆違規
    func violation(range: Range<String.Index>, reason: String) -> DependencyScanViolation {
        let line = source[..<range.lowerBound].filter { $0.isNewline }.count + 1
        let reference = String(source[range])
            .split(whereSeparator: \.isWhitespace)
            .joined(separator: " ")
        let referenceLimit = 120 // 避免過長的命中內容淹沒診斷重點
        return DependencyScanViolation(
            file: file.relativePath,
            line: line,
            reference: String(reference.prefix(referenceLimit)),
            reason: reason
        )
    }

    /// 列出 Feature 與 Service 邊界規則適用的子規則
    ///
    /// - Returns: 此檔案適用的邊界子規則
    func featureBoundarySubrules() -> [DependencyScanSubrule] {
        guard file.sourceTree == .production else {
            return []
        }

        let components = file.relativePath.split(separator: "/")
        var subrules: [DependencyScanSubrule] = []
        if components.count >= 2,
           components[0] == "Features",
           components.count < 3 || components[2] != "Data" {
            subrules.append(.featureOutsideData)
        }
        if isServiceFilename {
            subrules.append(.serviceFile)
        }
        return subrules
    }

    /// 找出 Feature 直接使用儲存與網路的型別，以及 Service 使用其他 Service
    ///
    /// - Parameter subrules: 此檔案適用的 Feature 或 Service 子規則
    /// - Returns: 違反適用子規則的清單
    func featureBoundaryViolations(
        for subrules: [DependencyScanSubrule]
    ) -> [DependencyScanViolation] {
        let filename = URL(fileURLWithPath: file.relativePath).lastPathComponent
        var violations: [DependencyScanViolation] = []

        if subrules.contains(.featureOutsideData) {
            let typePattern = #"\b(?:Preview)?(?:BuyLedgerDatabase|HTTPClient|UserDefaultsStore|AppConfigurationStore)(?:Protocol)?\b"#
            for match in DependencyConventionMatching.matches(typePattern, in: source) {
                violations.append(
                    violation(
                        range: match.range,
                        reason: "Feature 不得直接使用 Database、Client 或 Store"
                    )
                )
            }

            let swiftDataPatterns = [
                #"\b(?:ModelContext|ModelContainer)\b"#,
                #"@Environment\s*\(\s*\\\.modelContext\b"#,
                #"\.modelContainer\s*\("#,
                #"@Query\b"#,
            ]
            for pattern in swiftDataPatterns {
                for match in DependencyConventionMatching.matches(pattern, in: source) {
                    violations.append(
                        violation(
                            range: match.range,
                            reason: "Feature 不得直接使用 SwiftData context 或 container"
                        )
                    )
                }
            }
        }

        guard subrules.contains(.serviceFile) else {
            return violations
        }
        let serviceName = String(filename.dropLast(".swift".count).prefix { $0 != "+" })
        for match in DependencyConventionMatching.matches(#"\b([A-Z]\w*Service)\b"#, in: source) {
            guard let referencedService = match.captures.first.flatMap({ $0 }),
                  referencedService != serviceName else {
                continue
            }
            violations.append(
                violation(range: match.range, reason: "Service 不得使用另一個 Service")
            )
        }
        return violations
    }

    /// 找出讀取 `PersistenceContainer.shared` 的位置，以及 App 程式碼中宣告 `shared` 靜態屬性的位置
    ///
    /// - Returns: 讀取 `PersistenceContainer.shared` 或宣告 `shared` 靜態屬性的違規
    func sharedContainerViolations() -> [DependencyScanViolation] {
        let referencePattern = #"\bPersistenceContainer\s*\.\s*shared\b"#
        var violations = DependencyConventionMatching.matches(referencePattern, in: source).map {
            violation(range: $0.range, reason: "不得讀取 PersistenceContainer.shared")
        }

        guard file.sourceTree == .production else {
            return violations
        }
        let declarationPattern = #"\b(?:(?:nonisolated(?:\([^)]*\))?|private(?:\(set\))?|fileprivate|internal|public|package)\s+)*static\s+(?:(?:nonisolated(?:\([^)]*\))?|private(?:\(set\))?|fileprivate|internal|public|package)\s+)*(?:let|var)\s+shared\b"#
        for match in DependencyConventionMatching.matches(declarationPattern, in: source) {
            violations.append(
                violation(range: match.range, reason: "App 程式碼不得宣告 shared 靜態屬性")
            )
        }
        return violations
    }

    /// 找出 App target 中附掛 SwiftData model container 的呼叫
    ///
    /// - Returns: App target 中附掛 model container 的違規
    func appModelContainerViolations() -> [DependencyScanViolation] {
        let pattern = #"\.modelContainer\s*\("#
        return DependencyConventionMatching.matches(pattern, in: source).map {
            violation(range: $0.range, reason: "App target 不得出現 `.modelContainer(`")
        }
    }

    /// 找出讀取系統值的位置，組裝根不檢查
    ///
    /// - Returns: 讀取系統值的違規
    func systemValueViolations() -> [DependencyScanViolation] {
        if file.sourceTree == .production, file.relativePath == compositionRootPath {
            return []
        }
        let applicablePatterns = DependencySystemValuePattern.all.filter {
            file.sourceTree == .production || $0.appliesToUnitTests
        }
        return applicablePatterns.flatMap { pattern in
            pattern.expressions
                .flatMap { DependencyConventionMatching.matches($0, in: source) }
                .map { violation(range: $0.range, reason: pattern.reason) }
        }
    }
}
