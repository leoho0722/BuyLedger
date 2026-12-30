//
//  SwiftSourceSnapshot.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/30.
//

import Foundation

/// 一個目錄下全部 Swift 檔案的內容與詞法處理結果，建立後不再變動
struct SwiftSourceSnapshot<Processed: Sendable>: Sendable {

    // MARK: - Properties

    /// 掃描根目錄
    let root: URL

    /// 依路徑排序的原始檔
    let files: [File]

    // MARK: - Init

    /// 讀取根目錄下的全部 Swift 檔案並逐檔處理
    ///
    /// - Parameters:
    ///   - root: 掃描根目錄
    ///   - process: 對單一檔案內容做的詞法處理
    /// - Throws: 無法列舉目錄或讀取檔案時丟出 `SwiftSourceError`
    init(root: URL, process: (String) -> Processed) throws {
        let directory = SwiftSourceDirectory(root: root)
        self.root = root
        files = try directory.swiftFiles().map { url in
            let contents: String
            do {
                contents = try String(contentsOf: url, encoding: .utf8)
            } catch {
                throw SwiftSourceError.readFailed(underlying: error)
            }
            return File(
                url: url,
                relativePath: directory.relativePath(of: url),
                contents: contents,
                processed: process(contents)
            )
        }
    }

    /// 讀取並處理 iOS 平台目錄下的一個原始碼目錄
    ///
    /// - Parameters:
    ///   - iosPath: 相對於 iOS 平台目錄的路徑
    ///   - process: 對單一檔案內容做的詞法處理
    /// - Throws: 目錄讀不到任何 Swift 檔案時丟出 `SwiftSourceError.noSwiftFiles`，讀取失敗時丟出其他 `SwiftSourceError`
    init(iosPath: String, process: (String) -> Processed) throws {
        let root = TestPaths.iosRoot.appending(path: iosPath)
        try self.init(root: root, process: process)
        guard !files.isEmpty else {
            throw SwiftSourceError.noSwiftFiles(path: root.path)
        }
    }

    /// 以已處理好的檔案建立
    ///
    /// - Parameters:
    ///   - root: 掃描根目錄
    ///   - files: 根目錄下的原始檔
    init(root: URL, files: [File]) {
        self.root = root
        self.files = files
    }
}

// MARK: - Nested Types

extension SwiftSourceSnapshot {

    /// 一個原始檔的內容與處理結果
    struct File: Sendable {

        /// 檔案位置
        let url: URL

        /// 相對於掃描根目錄的路徑
        let relativePath: String

        /// 原始內容
        let contents: String

        /// 詞法處理結果
        let processed: Processed
    }
}

// MARK: - Computed Properties

extension SwiftSourceSnapshot {

    /// 沒有任何檔案的結果，供只處理合成原始碼的案例建立掃描器
    static var empty: Self {
        Self(root: URL(filePath: "/"), files: [])
    }
}

// MARK: - Internal Method

extension SwiftSourceSnapshot {

    /// 取出子目錄的檔案，相對路徑改以子目錄為根且不重新處理
    ///
    /// - Parameter path: 相對於目前根目錄的子目錄
    /// - Returns: 子目錄的掃描結果
    func subdirectory(_ path: String) -> Self {
        let prefix = path + "/"
        return Self(
            root: root.appending(path: path),
            files: files.compactMap { file in
                guard file.relativePath.hasPrefix(prefix) else {
                    return nil
                }
                return File(
                    url: file.url,
                    relativePath: String(file.relativePath.dropFirst(prefix.count)),
                    contents: file.contents,
                    processed: file.processed
                )
            }
        )
    }
}

// MARK: - Stripped Sources

extension SwiftSourceSnapshot where Processed == StrippedSwiftSource {

    /// 以相對路徑為鍵、移除註解與字串後的內容
    var strippedSources: [String: String] {
        Dictionary(uniqueKeysWithValues: files.map { ($0.relativePath, $0.processed.text) })
    }
}
