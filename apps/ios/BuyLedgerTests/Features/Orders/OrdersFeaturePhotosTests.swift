//
//  OrdersFeaturePhotosTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/9.
//

import ComposableArchitecture
import Foundation
import Testing

@testable import BuyLedger

/// `OrdersFeature` 的單元測試，以 TestStore 逐步驗證既有訂單的照片編輯與未完成載入時的保留規則
@MainActor
@Suite(.dependencies(LedgerChangeClient.keepUnchanged))
struct OrdersFeaturePhotosTests {

    /// 驗證照片已載入且修改過時儲存，連同新照片一起寫入並更新清單
    ///
    /// - Note: 寫入走帶照片的 `saveOrderPersistingPhotos`
    /// - Note: 誤走不帶照片的 `saveOrder` 會因未覆寫而讓測試失敗
    @Test
    func presentation_修改既有訂單照片_儲存後更新訂單() async {
        // Given
        let original = LedgerOrder.fixture(id: "order-1", categories: ["美妝"])
        let photos = [Data([0x01]), Data([0x02])]

        var draft = OrderEditFeature.State(
            original: original,
            id: UUID(0),
            currentDate: TestEnvironment.fixedNow
        )
        draft.photos.photoLoadPhase = .loaded
        draft.photos.hasEditedPhotos = true
        draft.photos.draftPhotos = photos

        var state = OrdersFeature.State(orders: [original])
        state.refreshDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        state.presentation.destination = .edit(draft)

        let savedOrders = LockIsolated<[LedgerOrder]>([])
        let savedBases = LockIsolated<[LedgerOrder]>([])
        let store = TestStore(initialState: state) {
            OrdersFeature()
        } withDependencies: {
            $0.orderService.saveOrderPersistingPhotos = { order, base in
                savedOrders.withValue {
                    $0.append(order)
                }
                savedBases.withValue {
                    $0.append(base)
                }
            }
        }
        let expectedOrder = LedgerOrder.fixture(id: "order-1", categories: ["美妝"], photos: photos)

        // When
        await store.send(.presentation(.destination(.presented(.edit(.view(.saveTapped))))))

        // Then
        await store.receive(\.presentation.destination.presented.edit.delegate.saveRequested) {
            $0.$orders.withLock {
                $0 = [expectedOrder]
            }
        }
        await store.receive(\.presentation.delegate.saveRequested, draft)
        await store.receive(\.writes.saveRequested) {
            $0.writes.pendingWriteCounts = [original.id: 1]
        }
        await store.receive(\.presentation.destination.dismiss) {
            $0.presentation.destination = nil
            $0.presentation.queue.isFormClosing = true
        }
        await store.receive(\.writes.saveResponse) {
            $0.writes.pendingWriteCounts = [:]
        }
        await store.receive(\.writes.delegate.saved)
        #expect(savedOrders.value == [expectedOrder])
        #expect(savedBases.value == [original])
    }

    /// 驗證照片未處於已載入狀態 (載入中、失敗或未載入) 時儲存，即使標記過照片修改，也只更新文字欄位並保留原照片
    ///
    /// - Parameter phase: 照片目前的載入狀態
    /// - Note: 寫入走不帶照片的 `saveOrder`
    /// - Note: 誤走 `saveOrderPersistingPhotos` 會因未覆寫而讓測試失敗
    @Test(arguments: [OrderEditPhotosFeature.State.PhotoLoadPhase.loading, .failed, .notLoaded])
    func presentation_照片尚未載入_保留原照片(phase: OrderEditPhotosFeature.State.PhotoLoadPhase) async {
        // Given
        let original = LedgerOrder.fixture(id: "order-1", categories: ["美妝"])

        var draft = OrderEditFeature.State(
            original: original,
            id: UUID(0),
            currentDate: TestEnvironment.fixedNow
        )
        draft.photos.photoLoadPhase = phase
        draft.photos.hasEditedPhotos = true
        draft.photos.draftPhotos = [Data([0xBB])]
        draft.draft.customerName = "照片尚未載入就儲存"

        var state = OrdersFeature.State(orders: [original])
        state.refreshDateContext(
            now: TestEnvironment.fixedNow,
            calendar: TestEnvironment.fixedCalendar()
        )
        state.presentation.destination = .edit(draft)

        let savedOrders = LockIsolated<[LedgerOrder]>([])
        let savedBases = LockIsolated<[LedgerOrder]>([])
        let store = TestStore(initialState: state) {
            OrdersFeature()
        } withDependencies: {
            $0.orderService.saveOrder = { order, base in
                savedOrders.withValue {
                    $0.append(order)
                }
                savedBases.withValue {
                    $0.append(base)
                }
            }
        }
        let expectedOrder = LedgerOrder.fixture(
            id: "order-1",
            customer: LedgerCustomer(name: "照片尚未載入就儲存", initials: "TC", tier: .regular),
            categories: ["美妝"]
        )

        // When
        await store.send(.presentation(.destination(.presented(.edit(.view(.saveTapped))))))

        // Then
        await store.receive(\.presentation.destination.presented.edit.delegate.saveRequested) {
            $0.$orders.withLock {
                $0 = [expectedOrder]
            }
        }
        await store.receive(\.presentation.delegate.saveRequested, draft)
        await store.receive(\.writes.saveRequested) {
            $0.writes.pendingWriteCounts = [original.id: 1]
        }
        await store.receive(\.presentation.destination.dismiss) {
            $0.presentation.destination = nil
            $0.presentation.queue.isFormClosing = true
        }
        await store.receive(\.writes.saveResponse) {
            $0.writes.pendingWriteCounts = [:]
        }
        await store.receive(\.writes.delegate.saved)
        #expect(savedOrders.value == [expectedOrder])
        #expect(savedBases.value == [original])
    }
}
