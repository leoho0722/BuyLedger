//
//  OrderMergeStoreFactoryTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Foundation
import SwiftUI
import Testing

@testable import BuyLedger

/// `OrderMergeStoreFactory` 的單元測試，涵蓋候選清單、搜尋、照片挑選、取消，以及 Preview 的固定資料
///
/// - Note: 狀態或輸出沒有出現時以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.minutes(1)))
struct OrderMergeStoreFactoryTests {

    // spectra-scenario: order-merge / Candidate eligibility filtering
    // spectra-scenario: order-merge / Candidates are grouped by date sections
    /// 驗證只列出同客戶、同幣別的訂單，依日期由新到舊分組，最後一段附上篩選說明
    ///
    /// - Throws: 建立資料庫、寫入資料或關閉資料庫失敗時丟出錯誤
    @Test("候選訂單依日期分組，最後一段附上篩選說明")
    func make_讀到訂單_依日期列出候選() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            try await seedCandidates(environment)
            let handle = OrderMergeStoreFactory.live(environment: environment.object).make("O1")
            let initial = handle.host.viewState

            // When
            await handle.host.waitUntil { $0.content != .loading }

            // Then
            let listed = sections(in: handle.host.viewState)
            #expect(initial == .makeSample())
            #expect(listed.map { $0.candidates.map(\.id) } == [["TODAY"], ["YESTERDAY"], ["OLD"]])
            #expect(
                listed.map(\.title) == [
                    .today,
                    .yesterday,
                    .otherYear(Date(timeIntervalSince1970: 1_640_966_400)),
                ]
            )
            #expect(
                listed.map(\.filterNotice) == [
                    nil,
                    nil,
                    OrderMergeSection.FilterNotice(currencyCode: "JPY", customerName: "陳美惠"),
                ]
            )
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證搜尋框的綁定立即讀回輸入的文字，清單只留下符合的訂單，沒有符合時是空的清單
    ///
    /// - Throws: 建立資料庫、寫入資料或關閉資料庫失敗時丟出錯誤
    @Test("搜尋時立即讀回文字並只留下符合的訂單")
    func binding_輸入搜尋文字_只留下符合的訂單() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            try await seedCandidates(environment)
            let handle = OrderMergeStoreFactory.live(environment: environment.object).make("O1")
            await handle.host.waitUntil { $0.content != .loading }
            let searchText = handle.host.binding(
                { $0.searchText },
                send: { Intent.SearchTextChanged(text: $0) }
            )

            // When
            searchText.wrappedValue = "yester"
            let matchedText = searchText.wrappedValue
            let matched = sections(in: handle.host.viewState).flatMap(\.candidates).map(\.id)
            searchText.wrappedValue = "沒有這筆"

            // Then
            #expect(matchedText == "yester")
            #expect(matched == ["YESTERDAY"])
            #expect(handle.host.viewState.content == .loaded([]))
            #expect(handle.close().isEmpty)
        }
    }

    // spectra-scenario: order-merge / Combined photos within the limit
    /// 驗證兩筆訂單的照片合計 5 張時直接交出兩筆編號與全部照片，主訂單的照片在前
    ///
    /// - Throws: 建立資料庫、寫入資料或關閉資料庫失敗時丟出錯誤
    @Test("照片沒有超過上限時直接交出兩筆訂單與全部照片")
    func send_照片沒有超過上限_直接交出全部照片() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let photos = makePhotos(count: 5)
            try await seedSources(environment, primary: photos[..<2], secondary: photos[2...])
            let handle = OrderMergeStoreFactory.live(environment: environment.object).make("O1")
            await handle.host.waitUntil { $0.content != .loading }

            // When
            handle.host.send(Intent.CandidateTapped(orderId: "O2"))
            let outputs = await handle.host.waitForOutputs()

            // Then
            let seed = SharedPresentation.orderedit.OrderEditSeed.Merge(
                primaryId: "O1",
                secondaryId: "O2",
                keptPhotoHashes: photos.map(\.sha256)
            )
            #expect(outputs == [.completed(seed: OrderFormSeed(seed))])
            #expect(handle.close().isEmpty)
        }
    }

    // spectra-scenario: order-merge / Combined photos exceed the limit
    /// 驗證兩筆訂單的照片合計 7 張時先挑選，勾滿 5 張後不能再勾，確認後依原本的順序交出保留的照片
    ///
    /// - Throws: 建立資料庫、寫入資料或關閉資料庫失敗時丟出錯誤
    @Test("照片超過上限時先挑選，確認後交出保留的照片")
    func send_照片超過上限_挑選後交出保留的照片() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let photos = makePhotos(count: 7)
            try await seedSources(environment, primary: photos[..<4], secondary: photos[4...])
            let handle = OrderMergeStoreFactory.live(environment: environment.object).make("O1")
            await handle.host.waitUntil { $0.content != .loading }

            // When
            handle.host.send(Intent.CandidateTapped(orderId: "O2"))
            await handle.host.waitUntil { $0.photoSelection != nil }
            let initial = handle.host.viewState.photoSelection
            handle.host.send(Intent.PhotoToggled(index: 6))
            let whenFull = handle.host.viewState.photoSelection
            handle.host.send(Intent.PhotoToggled(index: 0))
            handle.host.send(Intent.PhotoToggled(index: 6))
            handle.host.send(Intent.PhotoSelectionConfirmed.shared)
            let outputs = await handle.host.waitForOutputs()

            // Then
            #expect(initial?.photos.map(\.sha256) == photos.map(\.sha256))
            #expect(
                initial?.photos.map(\.isSelected)
                    == [true, true, true, true, true, false, false]
            )
            #expect(initial?.maximumCount == 5)
            #expect(whenFull == initial)
            let seed = SharedPresentation.orderedit.OrderEditSeed.Merge(
                primaryId: "O1",
                secondaryId: "O2",
                keptPhotoHashes: [1, 2, 3, 4, 6].map { photos[$0].sha256 }
            )
            #expect(outputs == [.completed(seed: OrderFormSeed(seed))])
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證由挑選照片返回候選清單，取消時交出一次關閉的要求
    ///
    /// - Throws: 建立資料庫、寫入資料或關閉資料庫失敗時丟出錯誤
    @Test("由挑選照片返回候選清單，取消時要求關閉")
    func send_返回後取消_回到候選清單並要求關閉() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let photos = makePhotos(count: 6)
            try await seedSources(environment, primary: photos[..<3], secondary: photos[3...])
            let handle = OrderMergeStoreFactory.live(environment: environment.object).make("O1")
            await handle.host.waitUntil { $0.content != .loading }
            handle.host.send(Intent.CandidateTapped(orderId: "O2"))
            await handle.host.waitUntil { $0.photoSelection != nil }

            // When
            handle.host.send(Intent.BackToCandidatesTapped.shared)
            let stepAfterBack = handle.host.viewState.step
            handle.host.send(Intent.CancelTapped.shared)
            handle.host.send(Intent.CancelTapped.shared)

            // Then
            #expect(stepAfterBack == .selectCandidate)
            #expect(handle.host.takeOutputs() == [.closeRequested])
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證 Preview 的 handle 顯示固定內容，送出意圖沒有輸出
    @Test("Preview 的 handle 顯示固定內容")
    func previewValue_固定資料_送出意圖沒有輸出() {
        // Given
        let handle = OrderMergeStoreFactory.previewValue.make("O1")

        // When
        handle.host.send(Intent.CancelTapped.shared)

        // Then
        #expect(handle.host.viewState == .sample)
        #expect(handle.close().isEmpty)
    }
}

// MARK: - Nested Types

private extension OrderMergeStoreFactoryTests {

    /// 送給共用 Store 的意圖
    typealias Intent = SharedPresentation.ordermerge.OrderMergeIntent
}

// MARK: - Private Method

private extension OrderMergeStoreFactoryTests {

    /// 寫入主訂單 `O1`、三天的候選訂單，以及客戶、幣別或狀態不符的訂單
    ///
    /// 固定的現在時間是臺北 2023 年 11 月 15 日上午
    ///
    /// - Parameter environment: 共用物件
    /// - Throws: 寫入失敗時丟出錯誤
    func seedCandidates(_ environment: KotlinReference<SharedEnvironment>) async throws {
        let service = makeOrderService(environment)
        let today = Date(timeIntervalSince1970: 1_700_000_000)
        let orders = [
            makeOrder(id: "O1", date: today),
            makeOrder(id: "TODAY", date: today),
            makeOrder(id: "YESTERDAY", date: today.addingTimeInterval(-86_400)),
            makeOrder(id: "OLD", date: Date(timeIntervalSince1970: 1_640_995_200)),
            makeOrder(id: "CUSTOMER", customerName: "林書宇", date: today),
            makeOrder(id: "CURRENCY", currency: .krw, date: today),
            makeOrder(id: "CANCELLED", status: .cancelled, date: today),
        ]
        for order in orders {
            try await service.createOrder(order)
        }
    }

    /// 寫入主訂單 `O1` 與候選訂單 `O2`，各有指定的照片
    ///
    /// - Parameters:
    ///   - environment: 共用物件
    ///   - primary: 主訂單的照片
    ///   - secondary: 候選訂單的照片
    /// - Throws: 寫入失敗時丟出錯誤
    func seedSources(
        _ environment: KotlinReference<SharedEnvironment>,
        primary: ArraySlice<Data>,
        secondary: ArraySlice<Data>
    ) async throws {
        let service = makeOrderService(environment)
        let date = Date(timeIntervalSince1970: 1_700_000_000)
        try await service.createOrder(makeOrder(id: "O1", date: date, photos: Array(primary)))
        try await service.createOrder(makeOrder(id: "O2", date: date, photos: Array(secondary)))
    }

    /// 建立測試用的訂單
    ///
    /// - Parameters:
    ///   - id: 訂單編號
    ///   - customerName: 客戶名稱
    ///   - currency: 交易幣別
    ///   - status: 訂單狀態
    ///   - date: 訂單日期
    ///   - photos: 照片內容
    /// - Returns: 寫入資料庫的訂單
    func makeOrder(
        id: String,
        customerName: String = "陳美惠",
        currency: CurrencyCode = .jpy,
        status: OrderStatus = .confirmed,
        date: Date,
        photos: [Data] = []
    ) -> LedgerOrder {
        .fixture(
            id: id,
            customer: LedgerCustomer(name: customerName, initials: "MH", tier: .regular),
            status: status,
            currency: currency,
            date: date,
            photos: photos
        )
    }

    /// 建立內容各不相同的照片
    ///
    /// - Parameter count: 張數
    /// - Returns: 依序的照片內容
    func makePhotos(count: UInt8) -> [Data] {
        (0..<count).map { Data([$0]) }
    }

    /// 建立讀寫同一個共用資料庫的訂單 Service
    ///
    /// - Parameter environment: 共用物件
    /// - Returns: 訂單 Service
    func makeOrderService(_ environment: KotlinReference<SharedEnvironment>) -> OrderService {
        SharedOrderTestAccess(environment: environment, makeUUID: { UUID() }).service
    }

    /// 取得目前列出的候選區段
    ///
    /// - Parameter viewState: 合併流程的畫面值
    /// - Returns: 依顯示順序的區段；還沒讀到時是空陣列
    func sections(in viewState: OrderMergeViewState) -> [OrderMergeSection] {
        guard case .loaded(let sections) = viewState.content else {
            return []
        }
        return sections
    }
}
