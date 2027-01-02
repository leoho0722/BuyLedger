//
//  SharedLedgerBridgeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedData
import BuyLedgerSharedDebugSupport
import Foundation
import Testing

@testable import BuyLedger

/// Swift 端讀取共用帳本的單元測試，每個入口至少呼叫一次
struct SharedLedgerBridgeTests {

    // spectra-scenario: kmp-shared-module / Calling every accessor on iOS
    /// 驗證測試的讀取物件讀得回寫入的每一種內容
    ///
    /// - Throws: 呼叫共用物件失敗時丟出錯誤
    @Test("測試的讀取物件讀得回寫入的每一種內容")
    func makeLedgerContentReader_寫入每一種內容_讀回相同的內容() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let orders = SharedOrderTestAccess(environment: environment, makeUUID: { UUID() })
            let campaigns = SharedCampaignTestAccess(environment: environment)
            let lookups = SharedLookupTestAccess(environment: environment)
            let feeItem = FeeItemInfo.fixture(name: "手續費")
            let paymentMethod = PaymentMethodInfo(name: "轉帳", isCardless: false, isBankTransfer: true)
            let source = OrderSourceInfo.fixture(name: "官網")
            let campaign = Campaign.fixture(id: "C1")
            let link = CampaignReminderLink(
                eventIdentifier: "event-1",
                reminderTimestamp: Date(timeIntervalSince1970: 5)
            )
            let order = LedgerOrder.fixture(id: "A1")

            // When
            try await lookups.putCategory("精品")
            try await lookups.putReconciliationStatus("待對帳")
            try await lookups.putPaymentMethod(paymentMethod)
            try await lookups.putFeeItem(feeItem)
            try await lookups.putOrderSource(source)
            try await campaigns.putCampaign(campaign)
            try await campaigns.putReminderLink(link, forCampaign: "C1")
            try await orders.putOrder(order)
            let catalog = try await lookups.fetchCatalog()

            // Then
            #expect(catalog.categories == ["精品"])
            #expect(catalog.reconciliationStatuses == ["待對帳"])
            #expect(catalog.paymentMethods == [paymentMethod])
            #expect(catalog.feeItems == [feeItem])
            #expect(catalog.orderSourceInfos == [source])
            #expect(try await campaigns.fetchCampaigns() == [campaign])
            #expect(try await campaigns.fetchReminderLinks() == ["C1": link])
            #expect(try await orders.fetchOrders() == [order])
        }
    }

    // spectra-scenario: swift-export-interop / A shared operation fails
    /// 驗證資料庫沒有開啟時測試的讀取物件以結果回報失敗，不會終止或當成沒有資料
    ///
    /// - Throws: 呼叫共用物件或刪除目錄失敗時丟出錯誤
    @Test("資料庫沒有開啟時，測試的讀取物件回報失敗")
    func makeLedgerContentReader_資料庫沒有開啟_回報失敗() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let environment = SharedLedgerTestSupport().makeEnvironment(in: directory)

        // When
        let result = try await makeLedgerContentReader(environment: environment).read()

        // Then
        guard case .failed(let failed) = result.sealedType() else {
            Issue.record("沒有開啟資料庫卻讀取成功")
            return
        }
        #expect(!failed.value.reason.isEmpty)
        try await environment.close()
        try directory.remove()
    }

    /// 驗證快照不受之後的寫入影響，照片檔不見時指出訂單
    ///
    /// - Throws: 呼叫共用物件或存取檔案失敗時丟出錯誤
    @Test
    func ledgerInspector_照片檔不見_指出訂單() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let photoReader = KotlinReference(
                makeLedgerPhotoReader(environment: environment.object)
            )
            let inspector = KotlinReference(environment.object.ledgerInspector())
            try await putOrder(.fixture(id: "A1"), photos: [Data([1, 2, 3])], in: environment)
            guard case .loaded(let loaded) = try await inspector.object.takeSnapshot().sealedType(),
                  case .loaded(let photos) = try await photoReader.object
                      .readPhotoPaths(orderId: "A1")
                      .sealedType() else {
                Issue.record("讀不到剛寫入的訂單")
                return
            }
            let snapshot = loaded.value.snapshot
            let storedPhotoPath = try #require(photos.value.paths.first)
            try await putOrder(.fixture(id: "A2"), photos: [], in: environment)

            // When
            let intact = try await inspector.object.checkPhotos(snapshot: snapshot, check: .CONTENT)
            try FileManager.default.removeItem(atPath: storedPhotoPath)
            let damaged = try await inspector.object.checkPhotos(snapshot: snapshot, check: .SIZE)
            let report = try await inspector.object.report(snapshot: snapshot, damagedPhotos: [])
            let integrity = try await inspector.object.checkIntegrity()

            // Then
            guard case .checked(let intactCheck) = intact.sealedType(),
                  case .checked(let damagedCheck) = damaged.sealedType() else {
                Issue.record("有一個操作的結果不是預期的種類")
                return
            }
            #expect(intactCheck.value.damagedPhotos.isEmpty)
            #expect(damagedCheck.value.damagedPhotos.map(\.orderId) == ["A1"])
            #expect(snapshot.orderCount == 1)
            #expect(!snapshot.fieldHashes(entity: "order", key: "A1").isEmpty)
            #expect(report.checksum != nil)
            #expect(report.records.map(\.key) == ["A1"])
            #expect(integrity == .PASSED)
        }
    }

    /// 驗證幣別清單的快取可以由 Swift 取代並讀回
    ///
    /// - Throws: 呼叫共用物件失敗時丟出錯誤
    @Test
    func currencyCache_取代快取_讀回代碼與更新時間() async throws {
        try await SharedTestLedger().withEnvironment { environment in
            // Given
            let cache = KotlinReference(environment.object.currencyCache())

            // When
            let written = try await cache.object.replaceAll(
                codes: ["USD", "JPY"],
                updatedAtEpochMillis: 1_001
            )
            let read = try await cache.object.fetch()

            // Then
            guard case .completed = written.sealedType(),
                  case .loaded(let loaded) = read.sealedType() else {
                Issue.record("快取沒有寫入或讀不回來：\(written)、\(read)")
                return
            }
            #expect(loaded.value.codes == ["JPY", "USD"])
            #expect(loaded.value.updatedAtEpochMillis == 1_001)
        }
    }
}

// MARK: - Private Method

private extension SharedLedgerBridgeTests {

    /// 放進一筆訂單與它的照片
    ///
    /// - Parameters:
    ///   - order: 共用模組的訂單，不含照片
    ///   - photos: 依顯示順序的照片內容
    ///   - environment: 資料庫已經開啟的共用物件
    /// - Throws: 寫不出照片暫存檔，或內容沒有寫入時丟出錯誤
    func putOrder(
        _ order: SharedData.RawOrder,
        photos: [Data],
        in environment: KotlinReference<SharedEnvironment>
    ) async throws {
        let directoryURL = URL(filePath: environment.object.photoStagingDirectory())
        let stagedPhotoPaths = try photos.map { photo in
            let fileURL = directoryURL.appending(path: UUID().uuidString)
            try photo.write(to: fileURL)
            return fileURL.path
        }
        let orderInput = KotlinReference(order)
        try await SharedContentTestWriter(environment: environment).write { writer in
            try await writer.object.putOrder(
                order: orderInput.object,
                stagedPhotoPaths: stagedPhotoPaths
            )
        }
    }
}
