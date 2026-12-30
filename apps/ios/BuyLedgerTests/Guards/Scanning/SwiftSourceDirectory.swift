//
//  SwiftSourceDirectory.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/3.
//

import Foundation

/// 守門掃描的原始碼根目錄，列舉其中的 Swift 檔案並轉換顯示路徑
struct SwiftSourceDirectory: Sendable {

    // MARK: - Properties

    /// 掃描根目錄
    let root: URL
}

// MARK: - Internal Method

extension SwiftSourceDirectory {

    /// 列出根目錄下的 Swift 原始檔，依路徑排序
    ///
    /// - Returns: 根目錄下的全部 Swift 檔案
    /// - Throws: 無法列舉目錄時丟出 `SwiftSourceError.directoryNotEnumerable`
    func swiftFiles() throws -> [URL] {
        guard let enumerator = FileManager.default.enumerator(
            at: root,
            includingPropertiesForKeys: nil
        ) else {
            throw SwiftSourceError.directoryNotEnumerable(path: root.path)
        }

        var files: [URL] = []
        for case let file as URL in enumerator where file.pathExtension == "swift" {
            files.append(file)
        }
        return files.sorted { $0.path < $1.path }
    }

    /// 把檔案絕對路徑轉為相對於掃描根目錄的路徑
    ///
    /// - Parameter file: 要顯示路徑的檔案
    /// - Returns: 根目錄內的相對路徑，或不在根目錄內的原始路徑
    func relativePath(of file: URL) -> String {
        let filePath = file.standardizedFileURL.path
        let rootPath = root.standardizedFileURL.path
        guard filePath.hasPrefix(rootPath) else {
            return filePath
        }
        return String(filePath.dropFirst(rootPath.count + 1))
    }
}
