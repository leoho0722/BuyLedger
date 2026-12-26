//
//  SharedStoreHostTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import SwiftUI
import Testing

@testable import BuyLedger

/// `SharedStoreHost` 的單元測試，以閉包建立的 Store 替身確認更新入口、訂閱與綁定
@MainActor
struct SharedStoreHostTests {

    /// 驗證建立宿主時只對映一次目前的狀態
    @Test("建立宿主時對映目前的狀態一次")
    func init_建立宿主_對映目前的狀態一次() {
        // Given
        let mock = MockSharedStore()
        mock.changeText("初始")

        // When
        let host = SharedStoreHost(source: mock.source)

        // Then
        #expect(host.viewState.text == "初始")
        #expect(mock.mappedTexts == ["初始"])
    }

    /// 驗證 `send` 返回前畫面的值已是新值，不需要訂閱
    @Test("送出意圖返回前畫面的值已更新")
    func send_意圖_返回前畫面值已更新() {
        // Given
        let mock = MockSharedStore()
        let host = SharedStoreHost(source: mock.source)

        // When
        host.send(.textChanged("abc"))

        // Then
        #expect(host.viewState.text == "abc")
    }

    /// 驗證沒有送出意圖、沒有狀態通知時，宿主不會自己讀取狀態
    @Test("狀態改變但沒有送出意圖與通知時畫面的值不變")
    func refresh_沒有送出意圖也沒有通知_畫面值不變() {
        // Given
        let mock = MockSharedStore()
        let host = SharedStoreHost(source: mock.source)

        // When
        mock.changeText("副作用改的")
        _ = host.takeOutputs()

        // Then
        #expect(host.viewState.text == "")
        #expect(mock.mappedTexts == [""])
    }

    /// 驗證輸出比狀態的通知先到時，處理輸出的當下畫面的值已經更新
    @Test("輸出比狀態的通知先到時，處理輸出時畫面的值已更新")
    func takeOutputs_輸出比狀態通知先到_畫面值已更新() {
        // Given
        let mock = MockSharedStore()
        let host = SharedStoreHost(source: mock.source)

        // When
        mock.changeText("副作用改的")
        mock.emit("Amy")
        let outputs = host.takeOutputs()

        // Then
        #expect(outputs == ["Amy"])
        #expect(host.viewState.text == "副作用改的")
    }

    // spectra-scenario: keyboard-dismissal-paths / A screen backed by a shared store holds focus in its view
    /// 驗證使用者換欄之後，其他狀態改變不影響聚焦的輸入欄
    @Test("輸入時聚焦的輸入欄維持不變")
    func focusedField_換欄後輸入_維持聚焦() {
        // Given
        let mock = MockSharedStore()
        let host = SharedStoreHost(source: mock.source)
        host.focusedField = .text
        host.send(.textChanged("1"))

        // When
        host.focusedField = .note
        host.send(.textChanged("12"))

        // Then
        #expect(host.focusedField == .note)
    }

    /// 驗證聚焦的輸入欄消失時取消聚焦，畫面的值沒有改變時不影響焦點
    @Test("聚焦的輸入欄消失時取消聚焦")
    func focusedField_輸入欄消失_取消聚焦() {
        // Given
        let mock = MockSharedStore()
        let host = SharedStoreHost(source: mock.source)
        host.focusedField = .text
        host.send(.touched)
        let focusAfterTouch = host.focusedField
        host.send(.textChanged("1"))

        // When
        host.send(.textChanged(""))

        // Then
        #expect(focusAfterTouch == .text)
        #expect(host.focusedField == nil)
    }

    // spectra-scenario: swift-export-interop / A stream element arrives
    /// 驗證狀態串流的通知到達後對映新的狀態
    @Test("狀態通知到達時對映新的狀態", .timeLimit(.minutes(1)))
    func observe_狀態通知到達_對映新狀態() async {
        // Given
        let mock = MockSharedStore()
        let host = SharedStoreHost(source: mock.source)
        let observation = Task { await host.observe {} }
        await mock.observed.wait()

        // When
        mock.changeText("副作用改的")
        mock.signalState()

        // Then
        #expect(host.viewState.text == "副作用改的")
        observation.cancel()
        await observation.value
    }

    /// 驗證通知的狀態物件和上次對映的相同時不重新對映
    // spectra-scenario: shared-presentation-store / The same state is delivered again
    @Test("送出後狀態串流再送達同一個狀態物件時不重新對映", .timeLimit(.minutes(1)))
    func observe_通知已對映過的狀態物件_不重新對映() async {
        // Given
        let mock = MockSharedStore()
        let host = SharedStoreHost(source: mock.source)
        let observation = Task { await host.observe {} }
        await mock.observed.wait()
        host.send(.textChanged("abc"))
        #expect(mock.mappedTexts == ["", "abc"])

        // When
        mock.signalState()

        // Then
        #expect(mock.mappedTexts == ["", "abc"])
        observation.cancel()
        await observation.value
    }

    // spectra-scenario: swift-export-interop / A stream element arrives
    /// 驗證新的狀態物件對映出相等的值時不指派
    // spectra-scenario: shared-presentation-store / A state that maps to an equal value
    @Test("新狀態對映出相等的值時不指派")
    func send_新狀態對映出相等的值_不指派() {
        // Given
        let mock = MockSharedStore()
        let host = SharedStoreHost(source: mock.source)
        host.send(.textChanged("abc"))
        let assignedRevision = host.viewState.revision

        // When
        host.send(.touched)

        // Then
        #expect(mock.mappedTexts == ["", "abc", "abc"])
        #expect(host.viewState.revision == assignedRevision)
    }

    /// 驗證第一次改變的狀態通知在第二次送出後才到達時，文字不會倒退
    // spectra-scenario: shared-presentation-store / An outdated state element arrives
    @Test("較舊的狀態通知晚到時文字不倒退", .timeLimit(.minutes(1)))
    func observe_較舊的狀態通知晚到_文字不倒退() async {
        // Given
        let mock = MockSharedStore()
        let host = SharedStoreHost(source: mock.source)
        let observation = Task { await host.observe {} }
        await mock.observed.wait()
        host.send(.textChanged("a"))
        host.send(.textChanged("ab"))

        // When
        mock.signalState()

        // Then
        #expect(host.viewState.text == "ab")
        #expect(mock.mappedTexts == ["", "a", "ab"])
        observation.cancel()
        await observation.value
    }

    /// 驗證呼叫的 `Task` 取消後結束狀態與輸出的訂閱
    @Test("呼叫的 Task 取消後結束訂閱", .timeLimit(.minutes(1)))
    func observe_呼叫的Task取消_結束訂閱() async {
        // Given
        let mock = MockSharedStore()
        let host = SharedStoreHost(source: mock.source)
        let observation = Task { await host.observe {} }
        await mock.observed.wait()
        #expect(mock.observerCount == 2)

        // When
        observation.cancel()
        await observation.value

        // Then
        #expect(mock.observerCount == 0)
    }

    /// 驗證停止訂閱期間發出的輸出在重新訂閱後交給父層一次
    // spectra-scenario: shared-presentation-store / An output emitted while the screen is covered
    @Test("停止訂閱期間發出的輸出重新訂閱後交出一次", .timeLimit(.minutes(1)))
    func observe_停止訂閱期間發出的輸出_重新訂閱後交出一次() async {
        // Given
        let mock = MockSharedStore()
        let handle = SharedStoreHandle(source: mock.source)
        let log = EventLog()
        let first = Task {
            await handle.host.observe { handle.deliverOutputs(to: { log.append($0) }) }
        }
        await mock.observed.wait()
        first.cancel()
        await first.value
        mock.emit("Amy")
        #expect(log.events.isEmpty)

        // When
        let delivered = Signal()
        let second = Task {
            await handle.host.observe {
                handle.deliverOutputs(to: { log.append($0) })
                delivered.send()
            }
        }
        await delivered.wait()

        // Then
        #expect(log.events == ["Amy"])
        second.cancel()
        await second.value
    }

    /// 驗證綁定寫入後立即讀回寫入的值
    // spectra-scenario: shared-presentation-store / Reading a binding after writing it
    @Test("綁定寫入後立即讀回寫入的值")
    func binding_寫入後立即讀回_讀到寫入的值() {
        // Given
        let mock = MockSharedStore()
        let host = SharedStoreHost(source: mock.source)
        let binding = host.binding({ $0.text }, send: { .textChanged($0) })

        // When
        binding.wrappedValue = "abc"

        // Then
        #expect(binding.wrappedValue == "abc")
    }

    /// 驗證綁定讀的是宿主目前的值，不是建立綁定時的副本
    @Test("綁定建立後宿主的值改變時讀到目前的值")
    func binding_建立後宿主的值改變_讀到目前的值() {
        // Given
        let mock = MockSharedStore()
        let host = SharedStoreHost(source: mock.source)
        let binding = host.binding({ $0.text }, send: { .textChanged($0) })

        // When
        host.send(.textChanged("之後的值"))

        // Then
        #expect(binding.wrappedValue == "之後的值")
    }
}
