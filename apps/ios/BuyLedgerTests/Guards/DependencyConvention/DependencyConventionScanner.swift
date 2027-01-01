//
//  DependencyConventionScanner.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/28.
//

import Foundation

/// 讀取 App、單元測試與 UI 測試原始碼，逐檔套用依賴規則並彙整違規
struct DependencyConventionScanner {

    // MARK: - Properties

    /// 要掃描的根目錄，依序處理
    let roots: [DependencyScanRoot]
}

// MARK: - Init

extension DependencyConventionScanner {

    /// 建立掃描 `apps/ios` 底下每個放 Swift 檔的目錄的掃描器
    init() {
        self.init(
            roots: [
                DependencyScanRoot(
                    url: TestPaths().iosRoot.appending(path: "BuyLedger"),
                    sourceTree: .production,
                    sharedSnapshot: GuardSourceSnapshots.blankedApp
                ),
                DependencyScanRoot(
                    url: TestPaths().iosRoot.appending(path: "BuyLedgerAccessibilityIDs"),
                    sourceTree: .production,
                    sharedSnapshot: GuardSourceSnapshots.blankedAccessibilityIDs
                ),
                DependencyScanRoot(
                    url: TestPaths().iosRoot.appending(path: "BuyLedgerTests"),
                    sourceTree: .unitTests,
                    sharedSnapshot: GuardSourceSnapshots.blankedUnitTests
                ),
                DependencyScanRoot(
                    url: TestPaths().iosRoot.appending(path: "BuyLedgerUITests"),
                    sourceTree: .uiTests,
                    sharedSnapshot: GuardSourceSnapshots.blankedUITests
                ),
            ]
        )
    }
}

// MARK: - Internal Method

extension DependencyConventionScanner {

    /// 遞迴掃描根目錄並收集依賴規則違規
    ///
    /// - Parameter rule: 要執行的依賴規則
    /// - Returns: 違規清單，先依檔案路徑再依行號排序
    /// - Throws: 根目錄不存在或不是目錄時丟 `DependencyScanError.sourceRootNotFound(path:)`；
    ///   檔案不在根目錄下時丟 `DependencyScanError.sourceFileOutsideRoot(path:)`；沒有任何適用檔案時丟
    ///   `DependencyScanError.noApplicableSourceFiles(rule:)`；子規則沒有適用檔案時丟
    ///   `DependencyScanError.noApplicableSubruleFiles(rule:subrule:)`；讀檔失敗時丟
    ///   `SwiftSourceError`
    func scan(rule: DependencyScanRule) throws -> [DependencyScanViolation] {
        let requiredSubrules: [DependencyScanSubrule]
        switch rule {
        case .featureBoundary:
            requiredSubrules = [.featureOutsideData, .serviceFile]

        case .removedFramework, .sharedContainer, .appModelContainer, .systemValue:
            requiredSubrules = []
        }

        var allViolations: [DependencyScanViolation] = []
        var applicableSourceCount = 0
        var applicableSubruleCounts: [DependencyScanSubrule: Int] = [:]

        for file in try readFiles() {
            guard let fileScan = DependencyConventionFileChecker(file: file).result(of: rule) else {
                continue
            }
            applicableSourceCount += 1
            for subrule in fileScan.applicableSubrules {
                applicableSubruleCounts[subrule, default: 0] += 1
            }
            allViolations.append(contentsOf: fileScan.violations)
        }

        guard applicableSourceCount > 0 else {
            throw DependencyScanError.noApplicableSourceFiles(rule: rule)
        }
        for subrule in requiredSubrules {
            guard applicableSubruleCounts[subrule, default: 0] > 0 else {
                throw DependencyScanError.noApplicableSubruleFiles(rule: rule, subrule: subrule)
            }
        }
        return allViolations.sorted { lhs, rhs in
            (lhs.file, lhs.line) < (rhs.file, rhs.line)
        }
    }
}

// MARK: - Private Method

private extension DependencyConventionScanner {

    /// 讀取所有根目錄下的 Swift 檔並標上來源類型
    ///
    /// - Returns: 各根目錄下的 Swift 檔，依根目錄順序與路徑排序
    /// - Throws: 根目錄不存在或不是目錄時丟 `DependencyScanError.sourceRootNotFound(path:)`；
    ///   檔案不在根目錄下時丟 `DependencyScanError.sourceFileOutsideRoot(path:)`；讀檔失敗時丟
    ///   `SwiftSourceError`
    func readFiles() throws -> [DependencyScanFile] {
        var files: [DependencyScanFile] = []
        for root in roots {
            let rootSnapshot = try snapshot(of: root)
            let rootPath = root.url.standardizedFileURL.path
            let prefix = rootPath.hasSuffix("/") ? rootPath : rootPath + "/"
            for source in rootSnapshot.files {
                let filePath = source.url.standardizedFileURL.path
                guard filePath.hasPrefix(prefix) else {
                    throw DependencyScanError.sourceFileOutsideRoot(path: filePath)
                }
                files.append(
                    DependencyScanFile(
                        relativePath: String(filePath.dropFirst(prefix.count)),
                        sourceTree: root.sourceTree,
                        blankedContents: source.processed.text
                    )
                )
            }
        }
        return files
    }

    /// 取得根目錄下 Swift 檔的內容，有共用掃描結果時沿用
    ///
    /// - Parameter root: 要讀取的根目錄
    /// - Returns: 根目錄的掃描結果
    /// - Throws: 根目錄不存在或不是目錄時丟 `DependencyScanError.sourceRootNotFound(path:)`；讀檔失敗時
    ///   丟 `SwiftSourceError`
    func snapshot(
        of root: DependencyScanRoot
    ) throws -> SwiftSourceSnapshot<BlankedSwiftSource> {
        if let sharedSnapshot = root.sharedSnapshot {
            return try sharedSnapshot.get()
        }

        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: root.url.path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            throw DependencyScanError.sourceRootNotFound(path: root.url.standardizedFileURL.path)
        }
        return try SwiftSourceSnapshot(root: root.url, process: BlankedSwiftSource.init)
    }
}
