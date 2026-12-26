//
//  LedgerRefreshGate.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

/// 帳本內容改變時要不要重新讀取，訂單、主檔目錄與開團的載入功能共用
///
/// 只記錄讀取的序號並判斷下一步，不讀依賴也不執行 effect；回應要讀取時，已經記下這次讀取的序號
struct LedgerRefreshGate: Equatable, Sendable {

    // MARK: - Properties

    /// 目前內容或進行中的讀取開始之前的變更序號；還沒讀過或重新讀取失敗時為 `nil`
    private(set) var readSequence: Int64?

    /// 現在不能重新讀取，之後要補一次
    private(set) var needsRefresh = false

    /// 記憶體的內容比資料庫新，還在等寫入的回應
    var isHoldingRefreshes = false
}

// MARK: - Nested Types

extension LedgerRefreshGate {

    /// 收到讀取結果之後要做的事
    enum Resolution: Equatable, Sendable {

        /// 套用結果；第一次載入失敗時顯示失敗
        case apply

        /// 套用第一次載入的結果，再重新讀取一次
        case applyThenRefresh

        /// 丟掉結果，等寫入回應之後再讀
        case discard

        /// 丟掉結果，立刻重新讀取一次
        case readAgain

        /// 重新讀取失敗，保留目前的內容，下一次變更再試
        case keepContent
    }
}

// MARK: - Internal Method

extension LedgerRefreshGate {

    /// 記下即將開始的讀取
    ///
    /// - Parameter sequence: 讀取開始之前的變更序號
    mutating func beginRead(sequence: Int64) {
        readSequence = sequence
        needsRefresh = false
    }

    /// 收到變更通知
    ///
    /// - Parameters:
    ///   - sequence: 通知帶來的變更序號
    ///   - currentSequence: 目前的變更序號
    ///   - hasLoaded: 內容是否已經載入成功
    ///   - isLoading: 第一次載入是否還在進行
    /// - Returns: 要以取消前一次的方式重新讀取時為 `true`
    mutating func requestRefresh(
        sequence: Int64,
        currentSequence: Int64,
        hasLoaded: Bool,
        isLoading: Bool
    ) -> Bool {
        // 從沒載入過的內容留給之後的第一次載入
        guard hasLoaded || isLoading else {
            return false
        }
        // 讀取是在這個變更之後才開始的
        if let readSequence, sequence <= readSequence {
            return false
        }
        return restartRefresh(
            sequence: currentSequence,
            hasLoaded: hasLoaded,
            isLoading: isLoading
        )
    }

    /// 進行中的讀取已經過時，不比對通知的序號就重新讀取
    ///
    /// - Parameters:
    ///   - sequence: 目前的變更序號
    ///   - hasLoaded: 內容是否已經載入成功
    ///   - isLoading: 第一次載入是否還在進行
    /// - Returns: 要以取消前一次的方式重新讀取時為 `true`
    mutating func restartRefresh(sequence: Int64, hasLoaded: Bool, isLoading: Bool) -> Bool {
        guard hasLoaded || isLoading else {
            return false
        }
        guard !isLoading, !isHoldingRefreshes else {
            needsRefresh = true
            return false
        }
        beginRead(sequence: sequence)
        return true
    }

    /// 收到讀取結果
    ///
    /// - Parameters:
    ///   - sequence: 這次讀取開始之前的變更序號
    ///   - currentSequence: 目前的變更序號
    ///   - isFirstLoad: 是否為第一次載入的結果
    ///   - isSuccess: 是否讀到完整內容
    /// - Returns: 這次結果的處理方式
    mutating func finishRead(
        sequence: Int64,
        currentSequence: Int64,
        isFirstLoad: Bool,
        isSuccess: Bool
    ) -> Resolution {
        if isFirstLoad {
            // 第一次載入一定要有結果，不會一直停在載入中
            guard needsRefresh || sequence < currentSequence else {
                return .apply
            }
            beginRead(sequence: currentSequence)
            return .applyThenRefresh
        }
        if isHoldingRefreshes {
            needsRefresh = true
            return .discard
        }
        if sequence < currentSequence {
            beginRead(sequence: currentSequence)
            return .readAgain
        }
        guard isSuccess else {
            readSequence = nil
            return .keepContent
        }
        return .apply
    }
}
