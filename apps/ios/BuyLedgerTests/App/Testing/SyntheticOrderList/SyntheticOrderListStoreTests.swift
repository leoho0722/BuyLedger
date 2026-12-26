//
//  SyntheticOrderListStoreTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import SwiftUI
import Testing
import UIKit

@testable import BuyLedger

/// 真的外觀類別經宿主使用時的行為，以合成訂單清單的 Store 驗證
@MainActor
struct SyntheticOrderListStoreTests {

    /// 驗證列依 UTC 的日期分組，每一天一個區段
    ///
    /// - Parameters:
    ///   - rowCount: 清單的筆數
    ///   - sectionCount: 預期的區段數
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test(
        "列依日期分組",
        .timeLimit(.minutes(1)),
        arguments: [(2_000, 926), (240, 111)] as [(Int32, Int)]
    )
    func currentState_列建立完成_依日期分組(rowCount: Int32, sectionCount: Int) async throws {
        try await SyntheticOrderListTestSupport.withStore(rowCount: rowCount) { facade in
            // When
            let sections = facade.currentState().sections

            // Then
            #expect(sections.count == sectionCount)
            #expect(sections.flatMap(\.rows).count == Int(rowCount))
            #expect(Set(sections.map(\.dayStartEpochMillis)).count == sectionCount)
        }
    }

    /// 驗證逐字輸入 `customer 1` 時，只有輸入完整才篩掉列
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    @Test("逐字輸入搜尋文字的符合筆數", .timeLimit(.minutes(1)))
    func send_逐字輸入搜尋文字_完整輸入時符合507列() async throws {
        try await SyntheticOrderListTestSupport.withStore(rowCount: 2_000) { facade in
            // When
            let counts = (1...10).map { length in
                let text = String("customer 1".prefix(length))
                facade.send(intent: SyntheticOrderListIntent.SearchTextChanged(text: text))
                return facade.currentState().sections.flatMap(\.rows).count
            }

            // Then
            #expect(
                counts == [2_000, 2_000, 2_000, 2_000, 2_000, 2_000, 2_000, 2_000, 2_000, 507]
            )
        }
    }

    /// 驗證資料沒有改變時，搜尋前後的每一列都是同一個物件
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    // spectra-scenario: shared-presentation-store / Typing in a search field
    @Test("輸入搜尋文字時每一列沿用同一個物件", .timeLimit(.minutes(1)))
    func send_搜尋文字_沿用同一個列物件() async throws {
        try await SyntheticOrderListTestSupport.withStore { facade in
            // Given
            let rows = facade.currentState().sections.flatMap(\.rows)
            let rowsByID = Dictionary(uniqueKeysWithValues: rows.map { ($0.id, $0) })

            // When
            facade.send(intent: SyntheticOrderListIntent.SearchTextChanged(text: "customer 1"))
            let matches = facade.currentState().sections.flatMap(\.rows)
            facade.send(intent: SyntheticOrderListIntent.SearchTextChanged(text: ""))
            let restored = facade.currentState().sections.flatMap(\.rows)

            // Then
            #expect(matches.count == 62)
            #expect(matches.allSatisfy { rowsByID[$0.id] === $0 })
            #expect(restored.count == 240)
            #expect(restored.allSatisfy { rowsByID[$0.id] === $0 })
        }
    }

    /// 驗證資料改變後在背景建立新的列，完成之前畫面仍是原本的列
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    // spectra-scenario: shared-presentation-store / The data changes
    @Test("重新建立列的期間保留原本的列", .timeLimit(.minutes(1)))
    func send_重新建立列_完成前保留原本的列() async throws {
        try await SyntheticOrderListTestSupport.withStore { facade in
            // Given
            let oldRows = facade.currentState().sections.flatMap(\.rows)

            // When
            facade.send(intent: SyntheticOrderListIntent.RebuildRequested.shared)
            let pendingRows = facade.currentState().sections.flatMap(\.rows)
            try await SyntheticOrderListTestSupport.waitForRows(of: facade, generation: 2)
            let newRows = facade.currentState().sections.flatMap(\.rows)

            // Then
            #expect(pendingRows.count == 240)
            #expect(zip(oldRows, pendingRows).allSatisfy { $0 === $1 })
            #expect(newRows.map(\.id) == oldRows.map(\.id))
            #expect(zip(oldRows, newRows).allSatisfy { $0 !== $1 })
        }
    }

    /// 驗證同一個 Kotlin 狀態取兩次、經狀態串流收到時都是同一個 Swift 物件，宿主才不會重複對映
    ///
    /// - Throws: 建立或關閉共用物件失敗，或串流中斷時丟出錯誤
    @Test("同一個狀態一律是同一個 Swift 物件", .timeLimit(.minutes(1)))
    func currentState_同一個狀態_取得同一個物件() async throws {
        try await SyntheticOrderListTestSupport.withStore { facade in
            // Given
            let state = facade.currentState()

            // When
            let stateReadAgain = facade.currentState()
            var receivedState: SyntheticOrderListState?
            for try await element in facade.state.asAsyncSequence() {
                receivedState = element
                break
            }

            // Then
            #expect(stateReadAgain === state)
            #expect(receivedState === state)
        }
    }

    /// 驗證畫面被蓋住時發出的輸出留到重新出現時才交給父層，而且只交一次
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    // spectra-scenario: shared-presentation-store / An output emitted while the screen is covered
    @Test("停止收集後送出的輸出在重新收集時恰好收到一次", .timeLimit(.minutes(1)))
    func observe_停止收集後送出再重新收集_恰好收到一次() async throws {
        try await SyntheticOrderListTestSupport.withStore { facade in
            // Given
            let handle = SyntheticOrderListTestSupport.makeHandle(facade: facade)
            let savedNotes = EventLog()
            let firstVisitStarted = Signal()
            let firstVisit = Task {
                await handle.host.observe {
                    recordSavedNotes(of: handle, in: savedNotes)
                    firstVisitStarted.send()
                }
            }
            await firstVisitStarted.wait()
            firstVisit.cancel()
            await firstVisit.value

            // When
            handle.host.send(SyntheticOrderListIntent.SaveRequested.shared)
            let notesWhileCovered = savedNotes.events
            let secondVisitStarted = Signal()
            let secondVisit = Task {
                await handle.host.observe {
                    recordSavedNotes(of: handle, in: savedNotes)
                    secondVisitStarted.send()
                }
            }
            await secondVisitStarted.wait()

            // Then
            #expect(notesWhileCovered.isEmpty)
            #expect(savedNotes.events == ["已付訂金"])
            #expect(facade.takeOutputs().isEmpty)
            secondVisit.cancel()
            await secondVisit.value
        }
    }

    /// 驗證兩個 view 顯示同一個 Store 時，兩邊都收到通知後輸出合計只交給父層一次
    ///
    /// - Throws: 建立或關閉共用物件失敗，或沒有可用的視窗場景時丟出錯誤
    // spectra-scenario: shared-presentation-store / Two views of one element
    @Test("兩個 view 合計收到一次輸出", .timeLimit(.minutes(1)))
    func body_兩個view顯示同一個Store_輸出合計交付一次() async throws {
        try await SyntheticOrderListTestSupport.withStore { facade in
            // Given
            let bothSubscribed = Signal()
            let bothNotified = Signal()
            let handle = makeHandle(
                facade: facade,
                bothSubscribed: bothSubscribed,
                bothNotified: bothNotified
            )
            let savedNotes = EventLog()
            let window = try await ViewLayoutMeasurementSupport.show(
                VStack {
                    makeContainer(handle: handle, log: savedNotes)
                    makeContainer(handle: handle, log: savedNotes)
                }
            )
            defer {
                window.isHidden = true
                window.rootViewController = nil
            }
            await bothSubscribed.wait()

            // When
            handle.host.send(SyntheticOrderListIntent.SaveRequested.shared)
            await bothNotified.wait()

            // Then
            #expect(savedNotes.events == ["已付訂金"])
        }
    }

    /// 驗證輸入的頭尾空白原樣留在狀態，儲存時才去除
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    // spectra-scenario: shared-presentation-store / Leading and trailing spaces
    @Test("頭尾的空白原樣保留，儲存時才去除", .timeLimit(.minutes(1)))
    func send_頭尾有空白的文字_原樣保留且儲存時去除() async throws {
        try await SyntheticOrderListTestSupport.withStore { facade in
            // Given
            let handle = SyntheticOrderListTestSupport.makeHandle(facade: facade)

            // When
            handle.host.send(SyntheticOrderListIntent.NoteChanged(text: " abc "))
            let note = handle.host.viewState.note
            handle.host.send(SyntheticOrderListIntent.SaveRequested.shared)
            let events = handle.host.takeOutputs()

            // Then
            #expect(note == " abc ")
            #expect(events == [.saved(note: "abc")])
        }
    }

    /// 驗證輸入「12.」與「12.5」時欄位依序寫入的數值，Store 先是 12 再是 12.5，並立即讀回
    ///
    /// - Throws: 建立或關閉共用物件失敗，或金額欄沒有綁定時丟出錯誤
    // spectra-scenario: shared-presentation-store / Typing a decimal separator
    @Test("金額欄依序寫入時保存正規化的字串", .timeLimit(.minutes(1)))
    func amountBinding_依序寫入整數與小數_保存正規化的字串() async throws {
        try await SyntheticOrderListTestSupport.withStore { facade in
            // Given
            let handle = SyntheticOrderListTestSupport.makeHandle(facade: facade)
            let screen = SyntheticOrderListScreen(handle: handle)
            let binding = try #require(screen.amountBinding(host: handle.host))

            // When
            binding.wrappedValue = Decimal.literal("12")
            let integerText = facade.currentState().amount
            binding.wrappedValue = Decimal.literal("12.50")

            // Then
            #expect(integerText == "12")
            #expect(facade.currentState().amount == "12.5")
            #expect(binding.wrappedValue == Decimal.literal("12.5"))
        }
    }

    /// 驗證金額格式錯誤時不提供編輯也不能儲存，並記一筆只有欄位名稱的 fault
    ///
    /// - Throws: 建立或關閉共用物件失敗時丟出錯誤
    // spectra-scenario: shared-presentation-store / A malformed amount in a form
    @Test("表單的金額格式錯誤時不可編輯也不可儲存", .timeLimit(.minutes(1)))
    func amountBinding_金額格式錯誤_不可編輯也不可儲存() async throws {
        try await SyntheticOrderListTestSupport.withStore { facade in
            // Given
            let faults = EventLog()
            let handle = SyntheticOrderListTestSupport.makeHandle(
                facade: facade,
                reader: SharedFieldReader(screenName: "測試清單", record: { faults.append($0) })
            )
            let screen = SyntheticOrderListScreen(handle: handle)

            // When
            handle.host.send(SyntheticOrderListIntent.AmountChanged(amount: "abc"))
            handle.host.send(SyntheticOrderListIntent.NoteChanged(text: "再改一次"))

            // Then
            #expect(handle.host.viewState.amount == nil)
            #expect(handle.host.viewState.canSave == false)
            #expect(screen.amountBinding(host: handle.host) == nil)
            #expect(faults.events == ["測試清單的欄位讀不懂：amount"])
        }
    }
}

// MARK: - Private Method

private extension SyntheticOrderListStoreTests {

    /// 建立計算輸出通知次數的 handle；讀取狀態以外都沿用正式的接法
    ///
    /// 每個訂閱開始時先收到一次通知，之後每個輸出再收到一次
    ///
    /// - Parameters:
    ///   - facade: 共用模組建立的 Store
    ///   - bothSubscribed: 兩個訂閱都開始時送出
    ///   - bothNotified: 兩個訂閱都收到第一個輸出的通知時送出
    /// - Returns: 新的 handle
    func makeHandle(
        facade: SyntheticOrderListStoreFacade,
        bothSubscribed: Signal,
        bothNotified: Signal
    ) -> SyntheticOrderListHandle {
        let mapping = SyntheticOrderListMapping(reader: .failingOnUnreadable)
        let source = SharedStoreSource(
            facade: facade,
            makeViewState: { mapping.makeViewState(from: $0) }
        )
        let notifications = EventLog()
        return SyntheticOrderListHandle(
            source: SharedStoreSource(
                currentState: { facade.currentState() },
                makeViewState: { mapping.makeViewState(from: $0) },
                send: source.send,
                takeOutputs: source.takeOutputs,
                observeState: source.observeState,
                observeOutputs: { onChange in
                    await source.observeOutputs {
                        onChange()
                        notifications.append("輸出通知")
                        switch notifications.events.count {
                        case 2:
                            bothSubscribed.send()
                        case 4:
                            bothNotified.send()
                        default:
                            break
                        }
                    }
                },
                close: source.close
            )
        )
    }

    /// 建立顯示自由文字的容器，父層把每次儲存的自由文字記進紀錄
    ///
    /// - Parameters:
    ///   - handle: 要顯示的 Store
    ///   - log: 記下自由文字的紀錄
    /// - Returns: 訂閱 `handle` 的畫面
    func makeContainer(
        handle: SyntheticOrderListHandle,
        log: EventLog
    ) -> some View {
        SharedStoreContainerView(handle: handle, onOutput: { record($0, in: log) }) { host, _ in
            Text(host.viewState.note)
        }
    }

    /// 取走等待中的輸出，記下每次儲存的自由文字
    ///
    /// - Parameters:
    ///   - handle: 要取走輸出的 handle
    ///   - log: 記下自由文字的紀錄
    func recordSavedNotes(of handle: SyntheticOrderListHandle, in log: EventLog) {
        handle.deliverOutputs { record($0, in: log) }
    }

    /// 記下一次儲存的自由文字
    ///
    /// - Parameters:
    ///   - event: 合成訂單清單的事件
    ///   - log: 記下自由文字的紀錄
    func record(_ event: SyntheticOrderListEvent, in log: EventLog) {
        switch event {
        case .saved(let note):
            log.append(note)
        }
    }
}
