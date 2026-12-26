//
//  APIError+SharedNetworkFailure.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities

// MARK: - Computed Properties

extension APIError {

    /// 共用程式碼使用的同一類網路失敗
    var sharedNetworkFailure: any SharedCapabilities.NetworkFailure {
        switch self {
        case .transport:
            return SharedCapabilities.NetworkFailure.Transport.shared

        case .http(let statusCode):
            return SharedCapabilities.NetworkFailure.Http(statusCode: Int32(statusCode))

        case .decoding:
            return SharedCapabilities.NetworkFailure.Decoding.shared

        case .appVerificationFailed:
            return SharedCapabilities.NetworkFailure.AppVerificationFailed.shared

        case .apiError(let code):
            return SharedCapabilities.NetworkFailure.Api(code: code)

        case .quotaExceeded:
            return SharedCapabilities.NetworkFailure.QuotaExceeded.shared

        case .invalidKey:
            return SharedCapabilities.NetworkFailure.InvalidKey.shared

        case .permissionDenied:
            return SharedCapabilities.NetworkFailure.PermissionDenied.shared
        }
    }
}
