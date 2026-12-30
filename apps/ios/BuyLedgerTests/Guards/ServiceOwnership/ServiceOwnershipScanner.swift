//
//  ServiceOwnershipScanner.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/16.
//

import Foundation

/// 唯讀掃描原始碼，收集服務宣告並執行服務擁有權的兩條守門規則
struct ServiceOwnershipScanner {

    // MARK: - Properties

    /// 已清空非程式碼文字的原始碼，相對路徑以掃描根目錄為準
    let sources: [ServiceOwnershipModels.SourceFile]

    // MARK: - Init

    /// 清空片段的非程式碼文字後建立
    ///
    /// - Parameter files: 測試建立的原始碼片段
    init(files: [ServiceOwnershipModels.SourceFile]) {
        sources = files.map {
            ServiceOwnershipModels.SourceFile(
                path: $0.path,
                contents: BlankedSwiftSource($0.contents).text
            )
        }
    }

    /// 以已清空非程式碼文字的掃描結果建立
    ///
    /// - Parameter snapshot: 原始碼目錄的掃描結果
    init(snapshot: SwiftSourceSnapshot<BlankedSwiftSource>) {
        sources = snapshot.files.map {
            ServiceOwnershipModels.SourceFile(path: $0.relativePath, contents: $0.processed.text)
        }
    }

    /// 唯讀讀取指定根目錄的原始碼後建立
    ///
    /// - Parameter root: 原始碼根目錄
    /// - Throws: 根目錄不存在或不是目錄、讀檔失敗時丟出錯誤
    init(root: URL) throws {
        let root = root.standardizedFileURL
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: root.path, isDirectory: &isDirectory),
              isDirectory.boolValue else {
            throw ServiceOwnershipModels.ScanError.sourceRootNotFound(path: root.path)
        }
        self.init(
            snapshot: try SwiftSourceSnapshot(root: root, process: BlankedSwiftSource.init)
        )
    }
}

// MARK: - Internal Method

extension ServiceOwnershipScanner {

    /// 收集服務並檢查擁有權與資料庫服務數量
    ///
    /// - Returns: 服務清單與兩條規則的違規
    /// - Throws: 沒有適用的服務宣告時丟出 `noServiceDeclarations`
    func scan() throws(ServiceOwnershipModels.ScanError) -> ServiceOwnershipModels.ScanResult {
        let rules = ServiceOwnershipRules(files: sources)
        let services = rules.collectedServices()
        guard !services.isEmpty else {
            throw .noServiceDeclarations
        }
        return ServiceOwnershipModels.ScanResult(
            services: services,
            foreignReferences: rules.foreignReferences(to: services),
            duplicateDatabaseServices: rules.duplicateDatabaseServices(in: services)
        )
    }
}
