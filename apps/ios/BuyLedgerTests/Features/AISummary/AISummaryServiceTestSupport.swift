//
//  AISummaryServiceTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/27.
//

import ComposableArchitecture
import Foundation

@testable import BuyLedger

/// 提供 AI 摘要 Service 測試共用的 Service 建立方式
enum AISummaryServiceTestSupport {}

// MARK: - Internal Method

extension AISummaryServiceTestSupport {

    /// 建立使用 `MockChatURLProtocol` 的正式 Service
    ///
    /// - Returns: 以替身 `URLSession` 建立的 `AISummaryService`
    static func makeService() -> AISummaryService {
        let urlSession = makeURLSession()
        return withDependencies {
            $0.urlSession = urlSession
        } operation: {
            AISummaryService.liveValue
        }
    }
}

// MARK: - Private Method

private extension AISummaryServiceTestSupport {

    /// 建立使用 `MockChatURLProtocol` 的 `URLSession`
    ///
    /// - Returns: 使用 `.ephemeral` 設定的 `URLSession`
    static func makeURLSession() -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [MockChatURLProtocol.self]
        return URLSession(configuration: configuration)
    }
}
