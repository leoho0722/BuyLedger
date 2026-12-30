//
//  SwiftSourceError.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/30.
//

/// 讀取守門掃描的原始碼失敗
enum SwiftSourceError: Error {

    /// 無法列舉目錄
    ///
    /// - Parameter path: 目錄路徑
    case directoryNotEnumerable(path: String)

    /// 目錄中沒有任何 Swift 檔案
    ///
    /// - Parameter path: 目錄路徑
    case noSwiftFiles(path: String)

    /// 找不到指定的原始檔
    ///
    /// - Parameter path: 原始檔路徑
    case fileNotFound(path: String)

    /// 讀取原始檔失敗
    ///
    /// - Parameter underlying: 原始錯誤
    case readFailed(underlying: any Error)
}

// MARK: - CustomStringConvertible

extension SwiftSourceError: CustomStringConvertible {

    var description: String {
        switch self {
        case .directoryNotEnumerable(let path):
            "無法列舉目錄：\(path)"

        case .noSwiftFiles(let path):
            "目錄中沒有 Swift 檔案：\(path)"

        case .fileNotFound(let path):
            "找不到原始檔：\(path)"

        case .readFailed(let underlying):
            "讀取原始檔失敗：\(underlying)"
        }
    }
}
