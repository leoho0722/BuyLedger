//
//  MockLaunchLedger.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2027/1/2.
//

import BuyLedgerSharedData
import Foundation
import KotlinRuntime

@testable import BuyLedger

/// 依測試的設定回報結果，並依序記下呼叫的帳本入口；移開時真的建立目標目錄
final class MockLaunchLedger: KotlinBase, SharedData.LaunchLedger {

    // MARK: - Properties

    /// 設定與記下的呼叫
    private let state: LockedValue<State>

    /// 是否只有空的資料庫檔案，開啟的結果仍是沒有帳本
    private let hasEmptyDatabaseFile: Bool

    /// 每次呼叫的當下以函式名稱執行，用來確認之前已經做好的事，或讓呼叫停在途中
    private let onCall: OnCall

    // MARK: - Init

    /// 指定開啟與建立的結果
    ///
    /// - Parameters:
    ///   - openResult: 開啟並檢查既有帳本的結果；建立成功之後一律可以使用
    ///   - createResult: 建立空帳本的結果
    ///   - moveResults: 每次移開依序回報的結果；用完之後都是已經移開
    ///   - hasEmptyDatabaseFile: 沒有帳本時是否留有空的資料庫檔案
    ///   - onCall: 每次呼叫的當下執行的工作
    init(
        openResult: Result = .usable,
        createResult: Result = .usable,
        moveResults: [MoveResult] = [],
        hasEmptyDatabaseFile: Bool = false,
        onCall: @escaping OnCall = { _ in }
    ) {
        state = LockedValue(
            State(openResult: openResult, createResult: createResult, moveResults: moveResults)
        )
        self.hasEmptyDatabaseFile = hasEmptyDatabaseFile
        self.onCall = onCall
        super.init()
    }

    // MARK: - Internal Method

    /// 帳本的資料庫檔案在不在；不記下呼叫，因為它不開啟帳本
    ///
    /// - Returns: 開啟的結果不是沒有帳本，或設定為只有空的檔案時為 `true`
    func hasDatabaseFile() -> Bool {
        state.value.openResult != .missing || hasEmptyDatabaseFile
    }

    /// 記下呼叫
    ///
    /// - Returns: 設定的開啟結果
    /// - Throws: `onCall` 丟出的錯誤
    func openAndCheck() async throws -> any SharedData.LaunchLedgerResult {
        try await record("openAndCheck")
        return state.value.openResult.sharedResult
    }

    /// 記下呼叫；成功時之後都可以開啟
    ///
    /// - Returns: 設定的建立結果
    /// - Throws: `onCall` 丟出的錯誤
    func create() async throws -> any SharedData.LaunchLedgerResult {
        try await record("create")
        let result = state.withValue { state in
            if state.createResult == .usable {
                state.openResult = .usable
            }
            return state.createResult
        }
        return result.sharedResult
    }

    /// 記下呼叫
    ///
    /// - Throws: `onCall` 丟出的錯誤
    func cleanUpPhotos() async throws {
        try await record("cleanUpPhotos")
    }

    /// 記下呼叫
    ///
    /// - Returns: 設定的帳本內容
    /// - Throws: `onCall` 丟出的錯誤
    func checkContents() async throws -> SharedData.LaunchLedgerContents {
        try await record("checkContents")
        return switch state.value.contents {
        case .noOrders: .NO_ORDERS
        case .photosMissing: .PHOTOS_MISSING
        case .complete: .COMPLETE
        case .unknown: .UNKNOWN
        }
    }

    /// 記下呼叫與目標，並依結果改變之後開啟的結果
    ///
    /// - Parameter targetDirectory: 移開後的目錄路徑
    /// - Returns: 設定的下一個移開結果
    /// - Throws: `onCall` 或建立目標目錄丟出的錯誤
    func moveAside(targetDirectory: String) async throws -> SharedData.MoveLedgerAsideResult {
        let target = URL(filePath: targetDirectory)
        state.withValue { $0.moveTargets.append(target.lastPathComponent) }
        try await record("moveAside")
        let result = state.withValue { state in
            state.moveResults.isEmpty ? .moved : state.moveResults.removeFirst()
        }
        switch result {
        case .moved:
            try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
            setOpenResult(.usable)
            return .MOVED

        case .directoryNotMoved:
            return .DIRECTORY_NOT_MOVED

        case .databaseNotCreated:
            try FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
            setOpenResult(.missing)
            return .DATABASE_NOT_CREATED
        }
    }
}

// MARK: - Nested Types

extension MockLaunchLedger {

    /// 每次呼叫的當下以函式名稱執行的工作
    typealias OnCall = @Sendable (String) async throws -> Void

    /// 開啟或建立帳本的結果
    enum Result: Equatable, Sendable {

        /// 可以使用
        case usable

        /// 沒有帳本
        case missing

        /// 不能使用
        ///
        /// - Parameters:
        ///   - reasonName: `LaunchFailureReason` 的名稱
        ///   - errorType: 錯誤的型別名稱
        case failed(reasonName: String, errorType: String? = nil)
    }

    /// 帳本的內容
    enum Contents: Sendable {

        /// 沒有訂單
        case noOrders

        /// 有訂單，但少了照片檔
        case photosMissing

        /// 有訂單，照片檔也都在
        case complete

        /// 讀取失敗
        case unknown
    }

    /// 移開帳本的結果
    enum MoveResult: Sendable {

        /// 已經移開，也建立了空的帳本
        case moved

        /// 目錄還在原本的位置
        case directoryNotMoved

        /// 目錄已經移開，但建立不出空的帳本
        case databaseNotCreated
    }

    /// 設定與記下的呼叫
    private struct State: Sendable {

        /// 開啟並檢查既有帳本的結果
        var openResult: Result

        /// 建立空帳本的結果
        var createResult: Result

        /// 帳本的內容
        var contents = Contents.complete

        /// 每次移開依序回報的結果
        var moveResults: [MoveResult]

        /// 依序呼叫過的函式名稱
        var calls: [String] = []

        /// 每次移開的目標目錄名稱
        var moveTargets: [String] = []
    }
}

// MARK: - Computed Properties

extension MockLaunchLedger {

    /// 依序呼叫過的函式名稱
    var calls: [String] {
        state.value.calls
    }

    /// 每次移開的目標目錄名稱
    var moveTargets: [String] {
        state.value.moveTargets
    }
}

private extension MockLaunchLedger.Result {

    /// 對應的共用模組型別；測試寫錯原因的名稱時是打不開
    var sharedResult: any SharedData.LaunchLedgerResult {
        switch self {
        case .usable:
            SharedData.LaunchLedgerResult.Usable.shared

        case .missing:
            SharedData.LaunchLedgerResult.Missing.shared

        case .failed(let reasonName, let errorType):
            SharedData.LaunchLedgerResult.Failed(
                reason: SharedData.LaunchFailureReason(reasonName) ?? .UNREADABLE,
                errorType: errorType
            )
        }
    }
}

// MARK: - Internal Method

extension MockLaunchLedger {

    /// 更換開啟並檢查既有帳本的結果
    ///
    /// - Parameter result: 新的結果
    func setOpenResult(_ result: Result) {
        state.withValue { $0.openResult = result }
    }

    /// 更換帳本的內容
    ///
    /// - Parameter contents: 新的內容
    func setContents(_ contents: Contents) {
        state.withValue { $0.contents = contents }
    }

    /// 更換建立空帳本的結果
    ///
    /// - Parameter result: 新的結果
    func setCreateResult(_ result: Result) {
        state.withValue { $0.createResult = result }
    }
}

// MARK: - Private Method

private extension MockLaunchLedger {

    /// 記下呼叫的函式，再執行 `onCall`
    ///
    /// - Parameter name: 函式名稱
    /// - Throws: `onCall` 丟出的錯誤
    func record(_ name: String) async throws {
        state.withValue { $0.calls.append(name) }
        try await onCall(name)
    }
}
