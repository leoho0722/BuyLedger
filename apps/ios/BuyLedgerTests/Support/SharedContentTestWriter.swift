//
//  SharedContentTestWriter.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedDebugSupport

@testable import BuyLedger

/// 測試準備共用資料庫的內容時使用的寫入，寫入之後已經建立的 Store 會收到變更
struct SharedContentTestWriter: Sendable {

    // MARK: - Properties

    /// 共用模組提供給測試的寫入
    private let writer: KotlinReference<SharedDebugSupport.LedgerContentWriter>

    // MARK: - Init

    /// 以共用模組的物件建立
    ///
    /// - Parameter environment: 共用模組的物件，資料庫要已經開啟
    init(environment: KotlinReference<SharedEnvironment>) {
        writer = KotlinReference(makeLedgerContentWriter(environment: environment.object))
    }
}

// MARK: - Nested Types

extension SharedContentTestWriter {

    /// 準備測試內容時的錯誤
    enum WriteError: Error {

        /// 內容沒有寫入
        ///
        /// - Parameter reason: 沒有寫入的原因
        case rejected(reason: String)
    }
}

// MARK: - Internal Method

extension SharedContentTestWriter {

    /// 執行一次寫入
    ///
    /// - Parameter operation: 使用共用模組的寫入，交出寫入的結果
    /// - Throws: 沒有寫入時丟出 `WriteError.rejected(reason:)`，否則丟出操作本身的錯誤
    func write(
        _ operation: (
            KotlinReference<SharedDebugSupport.LedgerContentWriter>
        ) async throws -> any SharedDebugSupport.ContentWriteResult
    ) async throws {
        switch try await operation(writer).sealedType() {
        case .written:
            return

        case .failed(let result):
            throw WriteError.rejected(reason: result.value.reason)
        }
    }
}
