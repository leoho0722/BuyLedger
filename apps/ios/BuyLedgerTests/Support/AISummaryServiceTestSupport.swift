//
//  AISummaryServiceTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/27.
//

import Foundation

@testable import BuyLedger

/// 提供使用 AI 摘要 Service 的測試共用的 Service 與串流回應
enum AISummaryServiceTestSupport {}

// MARK: - Nested Types

extension AISummaryServiceTestSupport {

    /// Anthropic 串流回應的一個 SSE 事件
    struct SSEEvent: Sendable {

        /// 事件名稱，放在 `event:` 行
        let name: String

        /// 事件資料的 JSON 文字，放在 `data:` 行
        let data: String

        /// `message_start` 事件，內容是一則還沒有任何內容的助理訊息
        ///
        /// - Returns: `message_start` 事件
        static func messageStart() -> Self {
            Self(
                name: "message_start",
                data: #"{"type":"message_start","message":{"id":"msg_1","type":"message","role":"assistant","content":[],"model":"claude-haiku-5-5","stop_reason":null,"stop_sequence":null}}"#
            )
        }

        /// 開始一個文字區塊的 `content_block_start` 事件
        ///
        /// - Returns: `content_block_start` 事件
        static func textBlockStart() -> Self {
            Self(
                name: "content_block_start",
                data: #"{"type":"content_block_start","index":0,"content_block":{"type":"text","text":""}}"#
            )
        }

        /// 一段文字的 `content_block_delta` 事件
        ///
        /// - Parameter text: 這一段的文字
        /// - Returns: `content_block_delta` 事件
        static func textDelta(_ text: String) -> Self {
            Self(
                name: "content_block_delta",
                data: #"{"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"\#(text)"}}"#
            )
        }

        /// 結束文字區塊的 `content_block_stop` 事件
        ///
        /// - Returns: `content_block_stop` 事件
        static func blockStop() -> Self {
            Self(name: "content_block_stop", data: #"{"type":"content_block_stop","index":0}"#)
        }

        /// 帶結束原因的 `message_delta` 事件
        ///
        /// - Parameter stopReason: `stop_reason` 的值
        /// - Returns: `message_delta` 事件
        static func messageDelta(stopReason: String) -> Self {
            Self(
                name: "message_delta",
                data: #"{"type":"message_delta","delta":{"stop_reason":"\#(stopReason)","stop_sequence":null}}"#
            )
        }

        /// 表示整則訊息結束的 `message_stop` 事件
        ///
        /// - Returns: `message_stop` 事件
        static func messageStop() -> Self {
            Self(name: "message_stop", data: #"{"type":"message_stop"}"#)
        }
    }
}

// MARK: - Internal Method

extension AISummaryServiceTestSupport {

    /// 建立使用 `MockChatURLProtocol` 的正式 Service
    ///
    /// - Returns: 以替身的連線設定建立的 `AISummaryService`
    static func makeService() -> AISummaryService {
        AISummaryService(sessionConfiguration: makeSessionConfiguration())
    }

    /// 組出一次完整回答的 SSE 事件：開始、各段文字、結束原因與結束
    ///
    /// - Parameters:
    ///   - texts: 依序輸出的文字片段
    ///   - stopReason: `message_delta` 的 `stop_reason`，預設為 `end_turn`
    /// - Returns: 依序排列的 SSE 事件
    static func makeAnswerEvents(texts: [String], stopReason: String = "end_turn") -> [SSEEvent] {
        var events: [SSEEvent] = [.messageStart(), .textBlockStart()]
        events += texts.map { SSEEvent.textDelta($0) }
        events += [.blockStop(), .messageDelta(stopReason: stopReason), .messageStop()]
        return events
    }

    /// 把 SSE 事件依序排成回應本文，每個事件是 `event: <名稱>`、`data: <JSON>` 與一個空行
    ///
    /// - Parameter events: 依序排列的 SSE 事件
    /// - Returns: 回應本文
    static func makeSSEBody(_ events: [SSEEvent]) -> Data {
        let text = events.map { "event: \($0.name)\ndata: \($0.data)\n\n" }.joined()
        return Data(text.utf8)
    }
}

// MARK: - Private Method

private extension AISummaryServiceTestSupport {

    /// 建立使用 `MockChatURLProtocol` 的連線設定
    ///
    /// - Returns: 除了替身 `URLProtocol`，其他設定和正式 App 相同的連線設定
    static func makeSessionConfiguration() -> URLSessionConfiguration {
        let configuration = AISummaryService.Connection().sessionConfiguration
        configuration.protocolClasses = [MockChatURLProtocol.self]
        return configuration
    }
}
