//
//  AISummaryServiceTestSupport.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/9/27.
//

import Foundation

@testable import BuyLedger

/// 提供使用 AI 摘要 Service 的測試共用的 Service 與串流回應
struct AISummaryServiceTestSupport {}

// MARK: - Nested Types

extension AISummaryServiceTestSupport {

    /// Anthropic 串流回應的一個 SSE 事件
    enum SSEEvent: Sendable {

        /// `message_start`，內容是一則還沒有任何內容的助理訊息
        case messageStart

        /// `content_block_start`，開始一個文字區塊
        case textBlockStart

        /// `content_block_delta`，內容是一段文字
        case textDelta(String)

        /// `content_block_stop`，結束文字區塊
        case blockStop

        /// `message_delta`，帶著結束原因 `stop_reason`
        case messageDelta(stopReason: String)

        /// `message_stop`，整則訊息結束
        case messageStop

        /// 自行指定名稱與資料的事件，用在錯誤事件或不合格式的資料
        case custom(name: String, data: String)

        /// 事件名稱，放在 `event:` 行
        var name: String {
            switch self {
            case .messageStart:
                return "message_start"

            case .textBlockStart:
                return "content_block_start"

            case .textDelta:
                return "content_block_delta"

            case .blockStop:
                return "content_block_stop"

            case .messageDelta:
                return "message_delta"

            case .messageStop:
                return "message_stop"

            case let .custom(name, _):
                return name
            }
        }

        /// 事件資料的 JSON 文字，放在 `data:` 行
        var data: String {
            switch self {
            case .messageStart:
                return #"{"type":"message_start","message":{"id":"msg_1","type":"message","role":"assistant","content":[],"model":"claude-haiku-5-5","stop_reason":null,"stop_sequence":null}}"#

            case .textBlockStart:
                return #"{"type":"content_block_start","index":0,"content_block":{"type":"text","text":""}}"#

            case let .textDelta(text):
                return #"{"type":"content_block_delta","index":0,"delta":{"type":"text_delta","text":"\#(text)"}}"#

            case .blockStop:
                return #"{"type":"content_block_stop","index":0}"#

            case let .messageDelta(stopReason):
                return #"{"type":"message_delta","delta":{"stop_reason":"\#(stopReason)","stop_sequence":null}}"#

            case .messageStop:
                return #"{"type":"message_stop"}"#

            case let .custom(_, data):
                return data
            }
        }
    }
}

// MARK: - Internal Method

extension AISummaryServiceTestSupport {

    /// 建立使用 `MockChatURLProtocol` 的正式 Service
    ///
    /// - Returns: 以替身的連線設定建立的 `AISummaryService`
    func makeService() -> AISummaryService {
        AISummaryService(sessionConfiguration: makeSessionConfiguration())
    }

    /// 組出一次完整回答的 SSE 事件：開始、各段文字、結束原因與結束
    ///
    /// - Parameters:
    ///   - texts: 依序輸出的文字片段
    ///   - stopReason: `message_delta` 的 `stop_reason`，預設為 `end_turn`
    /// - Returns: 依序排列的 SSE 事件
    func makeAnswerEvents(texts: [String], stopReason: String = "end_turn") -> [SSEEvent] {
        var events: [SSEEvent] = [.messageStart, .textBlockStart]
        events += texts.map { SSEEvent.textDelta($0) }
        events += [.blockStop, .messageDelta(stopReason: stopReason), .messageStop]
        return events
    }

    /// 把 SSE 事件依序排成回應本文，每個事件是 `event: <名稱>`、`data: <JSON>` 與一個空行
    ///
    /// - Parameter events: 依序排列的 SSE 事件
    /// - Returns: 回應本文
    func makeSSEBody(_ events: [SSEEvent]) -> Data {
        let text = events.map { "event: \($0.name)\ndata: \($0.data)\n\n" }.joined()
        return Data(text.utf8)
    }
}

// MARK: - Private Method

private extension AISummaryServiceTestSupport {

    /// 建立使用 `MockChatURLProtocol` 的連線設定
    ///
    /// - Returns: 除了替身 `URLProtocol`，其他設定和正式 App 相同的連線設定
    func makeSessionConfiguration() -> URLSessionConfiguration {
        let configuration = AISummaryService.Connection().sessionConfiguration
        configuration.protocolClasses = [MockChatURLProtocol.self]
        return configuration
    }
}
