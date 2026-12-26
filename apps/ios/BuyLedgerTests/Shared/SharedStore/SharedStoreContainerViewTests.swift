//
//  SharedStoreContainerViewTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import SwiftUI
import Testing
import UIKit

@testable import BuyLedger

/// `SharedStoreContainerView` 的測試，在真實視窗上確認訂閱與輸出的交付
@MainActor
struct SharedStoreContainerViewTests {

    /// 驗證顯示同一個元素的兩個 view 觀察同一個宿主，一個輸出只交給父層一次
    ///
    /// - Throws: 沒有可用的視窗場景時丟出
    // spectra-scenario: shared-presentation-store / Two views of one element
    @Test("同一個 Store 的兩個 view 合計收到一次輸出", .timeLimit(.minutes(1)))
    func body_同一個handle的兩個view_輸出只交給父層一次() async throws {
        // Given
        let mock = MockSharedStore(expectedObservers: 2)
        let handle = SharedStoreHandle(source: mock.source)
        let log = EventLog()
        let window = try await ViewLayoutMeasurementSupport.show(
            VStack {
                SharedStoreContainerView(handle: handle, onOutput: { log.append($0) }) { host, _ in
                    Text(host.viewState.text)
                }
                SharedStoreContainerView(handle: handle, onOutput: { log.append($0) }) { host, _ in
                    Text(host.viewState.text)
                }
            }
        )
        defer {
            window.isHidden = true
            window.rootViewController = nil
        }
        await mock.observed.wait()

        // When
        mock.emit("Amy")

        // Then
        #expect(log.events == ["Amy"])
    }

    /// 驗證畫面送出意圖後立即交出新的輸出，一個意圖發出的兩個輸出依序各交出一次
    ///
    /// - Throws: 沒有可用的視窗場景或畫面沒有建立送出閉包時丟出
    // spectra-scenario: shared-presentation-store / Two outputs of one intent
    @Test("畫面送出意圖後立即依序交出新的輸出", .timeLimit(.minutes(1)))
    func send_意圖發出兩個輸出_依序各交出一次() async throws {
        // Given
        let mock = MockSharedStore()
        let handle = SharedStoreHandle(source: mock.source)
        let log = EventLog()
        let box = SendBox()
        let window = try await ViewLayoutMeasurementSupport.show(
            SharedStoreContainerView(handle: handle, onOutput: { log.append($0) }) { _, send in
                let _ = box.capture(send)
                Color.clear
            }
        )
        defer {
            window.isHidden = true
            window.rootViewController = nil
        }
        await mock.observed.wait()
        let send = try #require(box.send)

        // When
        send(.outputsRequested(["已儲存", "關閉"]))

        // Then
        #expect(log.events == ["已儲存", "關閉"])
    }
}

// MARK: - Nested Types

private extension SharedStoreContainerViewTests {

    /// 保存容器傳給畫面的送出閉包
    final class SendBox {

        /// 最後一次建立畫面內容時拿到的送出閉包
        private(set) var send: (@MainActor (MockSharedStore.Intent) -> Void)?

        /// 記下送出閉包
        ///
        /// - Parameter send: 容器傳給畫面內容的送出閉包
        func capture(_ send: @escaping @MainActor (MockSharedStore.Intent) -> Void) {
            self.send = send
        }
    }
}
