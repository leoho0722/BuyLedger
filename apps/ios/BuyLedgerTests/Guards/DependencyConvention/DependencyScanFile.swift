//
//  DependencyScanFile.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/28.
//

/// 傳給單一依賴規則的 Swift 檔案內容
struct DependencyScanFile: Sendable {

    // MARK: - Properties

    /// 相對於所屬根目錄的路徑
    let relativePath: String

    /// 檔案屬於哪一棵目錄，決定各規則是否適用
    let sourceTree: DependencySourceTree

    /// 註解與字串換成空格後的檔案內容
    let blankedContents: String

    // MARK: - Init

    /// 以檔案原文建立
    ///
    /// - Parameters:
    ///   - relativePath: 相對於所屬根目錄的路徑
    ///   - sourceTree: 檔案屬於哪一棵目錄
    ///   - contents: 檔案完整文字
    init(relativePath: String, sourceTree: DependencySourceTree, contents: String) {
        self.init(
            relativePath: relativePath,
            sourceTree: sourceTree,
            blankedContents: BlankedSwiftSource(contents).text
        )
    }

    /// 以已換成空格的內容建立
    ///
    /// - Parameters:
    ///   - relativePath: 相對於所屬根目錄的路徑
    ///   - sourceTree: 檔案屬於哪一棵目錄
    ///   - blankedContents: 註解與字串換成空格後的檔案內容
    init(relativePath: String, sourceTree: DependencySourceTree, blankedContents: String) {
        self.relativePath = relativePath
        self.sourceTree = sourceTree
        self.blankedContents = blankedContents
    }
}
