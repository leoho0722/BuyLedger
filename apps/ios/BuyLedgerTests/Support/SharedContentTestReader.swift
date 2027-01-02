//
//  SharedContentTestReader.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2027/1/2.
//

import BuyLedgerShared
import BuyLedgerSharedDebugSupport

@testable import BuyLedger

/// 測試讀回共用資料庫的內容，讀取失敗時丟出錯誤
struct SharedContentTestReader: Sendable {

    // MARK: - Properties

    /// 共用模組提供給測試的讀取物件
    private let reader: KotlinReference<SharedDebugSupport.LedgerContentReader>

    // MARK: - Init

    /// 以共用模組的物件建立
    ///
    /// - Parameter environment: 共用模組的物件，資料庫要已經開啟
    init(environment: KotlinReference<SharedEnvironment>) {
        reader = KotlinReference(makeLedgerContentReader(environment: environment.object))
    }
}

// MARK: - Nested Types

extension SharedContentTestReader {

    /// 讀取內容時的錯誤
    enum ReadError: Error {

        /// 有內容讀不出來
        ///
        /// - Parameter reason: 共用模組回報的原因
        case unavailable(reason: String)
    }
}

// MARK: - Internal Method

extension SharedContentTestReader {

    /// 讀取照片以外的全部內容
    ///
    /// - Returns: 帳本的內容
    /// - Throws: 有內容讀不出來時丟出 `ReadError.unavailable(reason:)`，被取消時丟出取消的錯誤
    func read() async throws -> KotlinReference<SharedDebugSupport.LedgerContent> {
        switch try await reader.object.read().sealedType() {
        case .loaded(let result):
            return KotlinReference(result.value.content)

        case .failed(let result):
            throw ReadError.unavailable(reason: result.value.reason)
        }
    }
}
