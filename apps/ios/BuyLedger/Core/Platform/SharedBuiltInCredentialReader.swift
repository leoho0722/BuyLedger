//
//  SharedBuiltInCredentialReader.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import Foundation
import KotlinRuntime
import OSLog

/// 讀取建置時帶入 `Info.plist` 的金鑰；紀錄只寫設定名稱，不寫金鑰
final class SharedBuiltInCredentialReader: KotlinBase, SharedCapabilities.BuiltInCredentialReader {

    // MARK: - Properties

    /// 取用設定來源
    private let makeStore: MakeStore

    /// 寫下一筆紀錄
    private let record: Record

    // MARK: - Init

    /// 指定取用設定來源與寫下紀錄的方式，建立時不取用
    ///
    /// - Parameters:
    ///   - makeStore: 每次讀取金鑰時取用設定來源
    ///   - record: 寫下一筆紀錄，預設寫進 `AppLogger.inference`
    init(
        makeStore: @escaping MakeStore,
        record: @escaping Record = { AppLogger.inference.error("\($0, privacy: .public)") }
    ) {
        self.makeStore = makeStore
        self.record = record
        super.init()
    }

    // MARK: - Internal Method

    /// 讀取一把內建金鑰
    ///
    /// - Parameter name: 金鑰的設定名稱
    /// - Returns: 金鑰；沒有設定時記錄後回傳 `nil`
    func read(name: String) -> SharedCapabilities.SecretText? {
        guard let value = makeStore().string(forKey: name) else {
            record("AI 總結無法啟動：\(name) 未注入 (xcconfig 未設定)")
            return nil
        }
        return SharedCapabilities.SecretText(value: value)
    }
}

// MARK: - Nested Types

extension SharedBuiltInCredentialReader {

    /// 取用設定來源
    ///
    /// - Returns: 目前使用的設定來源
    typealias MakeStore = @Sendable () -> any AppConfigurationStoreProtocol

    /// 寫下一筆紀錄
    ///
    /// - Parameter message: 要寫下的內容
    typealias Record = @Sendable (_ message: String) -> Void
}
