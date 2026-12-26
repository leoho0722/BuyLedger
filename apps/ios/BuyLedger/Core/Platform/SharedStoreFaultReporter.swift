//
//  SharedStoreFaultReporter.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation
import KotlinRuntime
import OSLog

/// 記錄共用畫面 Store 的錯誤；代表程式寫錯的種類另外讓偵錯版中止
///
/// 寫下的內容只有錯誤種類與共用模組給的細節 (類別名稱、函式名稱或失敗的種類)，不含使用者資料
final class SharedStoreFaultReporter: KotlinBase, SharedPresentation.StoreFaultReporter {

    // MARK: - Properties

    /// 寫下一筆紀錄
    private let record: Record

    /// 讓偵錯版中止
    private let fail: Fail

    // MARK: - Init

    /// 指定寫下紀錄與中止的方式
    ///
    /// - Parameters:
    ///   - record: 以指定的等級寫下一筆紀錄，預設寫進 `AppLogger.sharedStore`
    ///   - fail: 讓偵錯版中止，預設 `assertionFailure`
    init(
        record: @escaping Record = { level, message in
            AppLogger.sharedStore.log(level: level, "\(message, privacy: .public)")
        },
        fail: @escaping Fail = { assertionFailure($0) }
    ) {
        self.record = record
        self.fail = fail
        super.init()
    }

    // MARK: - Internal Method

    /// 記錄一個錯誤；代表程式寫錯時，記錄後讓偵錯版中止
    ///
    /// 讀取失敗與離開畫面後寫入失敗是正常使用也會發生的情況，以較低的等級記錄
    ///
    /// - Parameters:
    ///   - kind: 錯誤的種類
    ///   - detail: 出錯的類別名稱，加上函式名稱或失敗的種類
    func report(kind: SharedPresentation.StoreFaultKind, detail: String) {
        let message = "\(kind)：\(detail)"
        guard kind.isProgrammingError else {
            record(.error, message)
            return
        }
        record(.fault, message)
        fail(message)
    }
}

// MARK: - Nested Types

extension SharedStoreFaultReporter {

    /// 寫下一筆紀錄
    ///
    /// - Parameters:
    ///   - level: 紀錄的等級
    ///   - message: 要寫下的內容
    typealias Record = @Sendable (_ level: OSLogType, _ message: String) -> Void

    /// 讓偵錯版中止
    ///
    /// - Parameter message: 中止時顯示的內容
    typealias Fail = @Sendable (_ message: String) -> Void
}
