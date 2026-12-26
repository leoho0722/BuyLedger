//
//  LedgerWriterBridgeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedData
import Foundation
import KotlinRuntime
import Testing

@testable import BuyLedger

/// Swift 端接上寫回掛勾與執行排他工作的單元測試
struct LedgerWriterBridgeTests {

    /// 驗證寫入成功、被拒絕與失敗時，掛勾都收到開始時取得的序號與結果，只有成功時帶操作
    ///
    /// - Throws: 呼叫共用物件失敗時丟出錯誤
    @Test
    func attachWriteBack_成功拒絕與失敗_掛勾收到序號與結果() async throws {
        try await SharedLedgerTestSupport.withWriteBackRecorder { environment, recorder in
            // Given
            let ledger = KotlinReference(environment.object.orderLedger())
            let order = SharedData.StagedOrder(order: .fixture(id: "A1"), stagedPhotoPaths: [])
            let orderWithoutFile = SharedData.StagedOrder(
                order: .fixture(id: "A2"),
                stagedPhotoPaths: ["/missing"]
            )

            // When
            _ = try await ledger.object.createOrder(order: order)
            _ = try await ledger.object.createOrder(order: order)
            _ = try await ledger.object.createOrder(order: orderWithoutFile)

            // Then
            let entries = recorder.entries
            #expect(entries.map(\.sequence) == [1, 2, 3])
            #expect(entries.map(\.resultCode.object) == [.WRITTEN, .REJECTED, .FAILED])
            #expect(entries.map { $0.operation?.object.name } == ["createOrder", nil, nil])
        }
    }

    /// 驗證需要寫回而還沒接上掛勾時寫入失敗，資料庫沒有改變；接上之後可以寫入
    ///
    /// - Throws: 呼叫共用物件失敗時丟出錯誤
    @Test
    func write_還沒接上掛勾_寫入失敗而且資料庫不變() async throws {
        try await SharedLedgerTestSupport.withLedger(requiresWriteBack: true) { environment in
            // Given
            let service = SharedOrderTestAccess(
                environment: environment,
                makeUUID: { UUID() }
            ).service
            let order = OrderServiceTestSupport.makeOrder(id: "A1")

            // When
            let error = await #expect(throws: OrderError.self) {
                try await service.createOrder(order)
            }
            let ordersBeforeAttaching = try await service.fetchOrders()
            let isAttached = environment.object.ledgerWriter()
                .attachWriteBack(writeBack: WriteBackRecorder())
            try await service.createOrder(order)
            let ordersAfterAttaching = try await service.fetchOrders()

            // Then
            #expect(error != nil)
            #expect(ordersBeforeAttaching == [])
            #expect(isAttached)
            #expect(ordersAfterAttaching.map(\.id) == ["A1"])
        }
    }

    /// 驗證掛勾只能接一次，之後的寫入仍然交給第一個
    ///
    /// - Throws: 呼叫共用物件失敗時丟出錯誤
    @Test
    func attachWriteBack_已經接上_維持第一個掛勾() async throws {
        try await SharedLedgerTestSupport.withWriteBackRecorder { environment, recorder in
            // Given
            let lateRecorder = WriteBackRecorder()
            let service = SharedCampaignTestAccess(environment: environment).service

            // When
            let isAttached = environment.object.ledgerWriter()
                .attachWriteBack(writeBack: lateRecorder)
            try await service.saveCampaign(.fixture(id: "C1", name: "四月團"))

            // Then
            #expect(!isAttached)
            #expect(recorder.operations.map(\.object.name) == ["saveCampaign"])
            #expect(lateRecorder.entries.isEmpty)
        }
    }

    /// 驗證排他工作執行期間寫入等待；工作丟出錯誤後寫入仍然繼續
    ///
    /// - Throws: 呼叫共用物件失敗時丟出錯誤
    @Test(.timeLimit(.hangLimit))
    func runExclusive_工作丟出錯誤_等待中的寫入照常完成() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let log = EventLog()
            let started = Signal()
            let canFinish = Signal()
            let work = ThrowingWork {
                started.send()
                await canFinish.wait()
                log.append("排他工作結束")
            }
            let service = SharedCampaignTestAccess(environment: environment).service

            // When
            async let exclusive: Void = environment.object.ledgerWriter().runExclusive(work: work)
            await started.wait()
            async let write: Void = {
                try await service.saveCampaign(.fixture(id: "C1", name: "四月團"))
                log.append("寫入完成")
            }()
            // 給沒有等待的實作時間先完成寫入，才看得出錯誤
            try await Task.sleep(for: .milliseconds(50))
            canFinish.send()
            try await exclusive
            try await write
            let campaigns = try await service.fetchCampaigns()

            // Then
            #expect(log.events == ["排他工作結束", "寫入完成"])
            #expect(campaigns.map(\.id) == ["C1"])
        }
    }
}

// MARK: - Nested Types

private extension LedgerWriterBridgeTests {

    /// 執行指定的動作後丟出錯誤的排他工作
    final class ThrowingWork: KotlinBase, SharedData.ExclusiveWork {

        /// 丟出錯誤前執行的動作
        private let action: @Sendable () async -> Void

        /// 指定丟出錯誤前執行的動作
        ///
        /// - Parameter action: 要執行的動作
        init(action: @escaping @Sendable () async -> Void) {
            self.action = action
            super.init()
        }

        /// 執行動作後丟出錯誤
        ///
        /// - Throws: 固定丟出 `CocoaError`
        func run() async throws {
            await action()
            throw CocoaError(.fileNoSuchFile)
        }
    }
}
