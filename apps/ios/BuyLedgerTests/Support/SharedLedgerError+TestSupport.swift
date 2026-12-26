//
//  SharedLedgerError+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedData

@testable import BuyLedger

// MARK: - Init

extension SharedLedgerError {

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

// MARK: - Computed Properties

extension SharedLedgerError {

    /// 要修改的項目在共用資料庫裡已經不存在
    static var missingItem: Self {
        .failed(diagnosticCode: "missingItem")
    }
}
