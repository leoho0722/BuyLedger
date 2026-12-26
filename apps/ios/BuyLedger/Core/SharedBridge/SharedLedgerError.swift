//
//  SharedLedgerError.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerSharedData

/// 讀寫共用資料庫失敗的原因；只有代碼，不含使用者輸入的內容，可以寫進問題紀錄
enum SharedLedgerError: Error, Equatable, Sendable {

    /// 讀寫失敗，沒有寫入任何資料
    ///
    /// - Parameter diagnosticCode: 供診斷的代碼
    case failed(diagnosticCode: String)

    /// 已經寫入，但是交回的內容讀不懂
    ///
    /// - Parameter diagnosticCode: 供診斷的代碼
    case committedWithUnreadableResult(diagnosticCode: String)

    /// 等待途中被取消，不能確定有沒有寫入
    case interrupted

    // MARK: - Properties

    /// 照片檔不在、讀不出來，或大小與內容和紀錄不同
    static let photoFileUnreadable = Self.failed(diagnosticCode: "photoFileUnreadable")

    /// 讀出基底之後內容一直又被改掉，沒有寫入
    static let outdatedContent = Self.failed(diagnosticCode: "outdatedContent")

    /// 要修改的項目在共用資料庫裡已經不存在
    static let missingItem = Self.failed(diagnosticCode: "missingItem")

    // MARK: - Init

    /// 以共用模組回報的失敗建立
    ///
    /// - Parameter failure: 共用模組回報的失敗
    init(_ failure: SharedData.LedgerFailure) {
        self = .failed(diagnosticCode: failure.diagnosticCode)
    }

    /// 以寫入回報的失敗建立
    ///
    /// - Parameter failure: 共用模組回報的失敗；寫入失敗時不會是 `FETCH_FAILED`，它表示寫入之後才整理不出內容
    init(writing failure: SharedData.LedgerFailure) {
        guard failure.kind == .FETCH_FAILED else {
            self.init(failure)
            return
        }

        self = .committedWithUnreadableResult(diagnosticCode: failure.diagnosticCode)
    }
}

// MARK: - Internal Method

extension SharedLedgerError {

    /// 呼叫共用模組一次；它把失敗都寫在結果裡，只有等待途中被取消時才丟出錯誤
    ///
    /// - Parameter operation: 呼叫共用模組的操作
    /// - Returns: 共用模組的結果
    /// - Throws: 被取消時丟出 `.interrupted`
    static func mapCall<Value>(
        _ operation: () async throws(any Error) -> Value
    ) async throws(SharedLedgerError) -> Value {
        do {
            return try await operation()
        } catch {
            throw .interrupted
        }
    }

    /// 執行一次沒有回傳內容的寫入
    ///
    /// - Parameter operation: 呼叫共用模組的操作
    /// - Throws: 共用模組回報失敗時丟出 `.failed(diagnosticCode:)`，被取消時丟出 `.interrupted`
    static func mapWrite(
        _ operation: () async throws(any Error) -> any SharedData.LedgerWriteResult
    ) async throws(SharedLedgerError) {
        if case .failed(let result) = try await mapCall(operation).sealedType() {
            throw SharedLedgerError(result.value.failure)
        }
    }
}

// MARK: - MirroredOperationError

extension SharedLedgerError: MirroredOperationError {

    /// 失敗的代碼
    var resultCode: String {
        switch self {
        case .failed(let diagnosticCode),
            .committedWithUnreadableResult(let diagnosticCode):
            return diagnosticCode

        case .interrupted:
            return "interrupted"
        }
    }

    /// 是否不能確定寫入有沒有完成；已經寫入卻交回失敗時也算，呼叫端才會要求比對
    var isOutcomeUnknown: Bool {
        switch self {
        case .failed:
            return false

        case .committedWithUnreadableResult, .interrupted:
            return true
        }
    }
}
