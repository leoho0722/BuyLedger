//
//  APIError+TestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/26.
//

import Foundation

@testable import BuyLedger

// MARK: - Computed Properties

extension APIError {

    /// 錯誤帶著的底層錯誤；這個類別沒有底層錯誤，或這一次沒有時為 `nil`
    var underlyingError: NSError? {
        switch self {
        case .transport(let underlying), .decoding(let underlying):
            return underlying as NSError

        case .appVerificationFailed(let underlying):
            return underlying.map { $0 as NSError }

        case .http, .apiError, .quotaExceeded, .invalidKey, .permissionDenied:
            return nil
        }
    }
}
