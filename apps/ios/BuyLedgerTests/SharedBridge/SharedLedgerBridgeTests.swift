//
//  SharedLedgerBridgeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedData
import BuyLedgerSharedMigration
import Foundation
import Testing

@testable import BuyLedger

/// Swift 端讀寫共用帳本、記錄影子期與對照公式的單元測試，每個入口至少呼叫一次
struct SharedLedgerBridgeTests {

    // spectra-scenario: kmp-shared-module / Calling every accessor on iOS
    // spectra-scenario: kmp-shared-module / An environment without a write-back
    /// 驗證訂單連同照片寫入後讀得回相同內容，編號重複與讀不懂的金額都以結果回報
    ///
    /// - Throws: 呼叫共用物件或存取檔案失敗時丟出錯誤
    @Test
    func orderLedger_寫入一筆訂單_讀回相同的內容與照片() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let ledger = KotlinReference(environment.object.orderLedger())
            let photoPath = try stagePhoto(Data([1, 2, 3]), in: ledger.object.photoStagingDirectory)
            let order = SharedData.RawOrder.fixture(id: "A1")
            let unreadableOrder = SharedData.RawOrder.fixture(id: "A1", chargedAmount: "abc")

            // When
            let created = try await ledger.object.createOrder(
                order: SharedData.StagedOrder(order: order, stagedPhotoPaths: [photoPath])
            )
            let collided = try await ledger.object.createOrder(
                order: SharedData.StagedOrder(order: order, stagedPhotoPaths: [])
            )
            let rejected = try await ledger.object.saveOrder(
                order: SharedData.StagedOrder(order: unreadableOrder, stagedPhotoPaths: []),
                base: order
            )

            // Then
            guard case .created = created.sealedType(),
                  case .identifierCollision(let collision) = collided.sealedType(),
                  case .failed(let failed) = rejected.sealedType(),
                  case .loaded(let orders) = try await ledger.object.fetchOrders().sealedType(),
                  case .loaded(let photos) = try await ledger.object.fetchOrderPhotos(orderId: "A1")
                      .sealedType() else {
                Issue.record("有一個操作的結果不是預期的種類")
                return
            }
            #expect(collision.value.orderId == "A1")
            #expect(failed.value.failure.kind == .DATA_CORRUPTION)
            #expect(failed.value.failure.reference == "A1")
            #expect(failed.value.failure.field == "chargedAmount")
            #expect(orders.value.orders == [order])
            let photo = try #require(photos.value.photos.first)
            #expect(photos.value.photos.count == 1)
            #expect(try Data(contentsOf: URL(filePath: photo.path)) == Data([1, 2, 3]))
        }
    }

    /// 驗證存檔、合併、取代照片與刪除訂單都能由 Swift 呼叫
    ///
    /// - Throws: 呼叫共用物件失敗時丟出錯誤
    @Test
    func orderLedger_合併後刪除_只留下已合併的來源() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let ledger = KotlinReference(environment.object.orderLedger())
            _ = try await ledger.object.createOrder(
                order: SharedData.StagedOrder(order: .fixture(id: "A1"), stagedPhotoPaths: [])
            )

            // When
            let saved = try await ledger.object.saveOrder(
                order: SharedData.StagedOrder(
                    order: .fixture(id: "A1", chargedAmount: "2000"),
                    stagedPhotoPaths: []
                ),
                base: .fixture(id: "A1")
            )
            let merged = try await ledger.object.mergeOrders(
                newOrder: SharedData.StagedOrder(order: .fixture(id: "M1"), stagedPhotoPaths: []),
                sources: [.fixture(id: "A1", chargedAmount: "2000")]
            )
            let replaced = try await ledger.object.saveOrderPersistingPhotos(
                order: SharedData.StagedOrder(order: .fixture(id: "M1"), stagedPhotoPaths: []),
                base: .fixture(id: "M1")
            )
            let removed = try await ledger.object.removeOrder(orderId: "M1")

            // Then
            guard case .saved = saved.sealedType(),
                  case .created = merged.sealedType(),
                  case .saved = replaced.sealedType(),
                  case .completed = removed.sealedType(),
                  case .loaded(let orders) = try await ledger.object.fetchOrders()
                      .sealedType() else {
                Issue.record("有一個操作的結果不是預期的種類")
                return
            }
            #expect(orders.value.orders.map(\.id) == ["A1"])
            #expect(orders.value.orders.map(\.status) == ["merged"])
            #expect(orders.value.orders.map(\.chargedAmount) == ["2000"])
        }
    }

    /// 驗證只更新訂單狀態與收款狀態都能由 Swift 呼叫，回傳更新後的訂單
    ///
    /// - Throws: 呼叫共用物件失敗時丟出錯誤
    @Test
    func orderLedger_更新狀態與收款狀態_回傳更新後的訂單() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let ledger = KotlinReference(environment.object.orderLedger())
            _ = try await ledger.object.createOrder(
                order: SharedData.StagedOrder(order: .fixture(id: "A1"), stagedPhotoPaths: [])
            )

            // When
            let updated = try await ledger.object.updateStatus(
                orders: [SharedData.RawSeenOrder(orderId: "A1", status: "confirmed")],
                status: "delivered"
            )
            let received = try await ledger.object.updateReceiptStatus(
                order: SharedData.RawSeenOrder(orderId: "A1", status: "delivered"),
                receiptStatus: "received"
            )

            // Then
            guard case .updated(let updatedResult) = updated.sealedType(),
                  case .updated(let receivedResult) = received.sealedType() else {
                Issue.record("有一個操作的結果不是預期的種類")
                return
            }
            #expect(updatedResult.value.orders.map(\.status) == ["delivered"])
            #expect(receivedResult.value.orders.map(\.status) == ["delivered"])
            #expect(receivedResult.value.orders.map(\.paymentReceiptStatus) == ["received"])
        }
    }

    /// 驗證開團與提醒寫入、改名與刪除的結果
    ///
    /// - Throws: 呼叫共用物件失敗時丟出錯誤
    @Test
    func campaignLedger_改名後刪除_回傳提醒的行事曆識別碼() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let ledger = KotlinReference(environment.object.campaignLedger())
            let link = SharedData.RawReminderLink(
                campaignId: "C1",
                eventIdentifier: "event-1",
                reminderEpochMillis: 5_000
            )

            // When
            let saved = try await ledger.object.saveCampaign(
                campaign: makeCampaign(name: "Spring"),
                base: nil
            )
            let linked = try await ledger.object.saveReminderLink(link: link)
            let renamed = try await ledger.object.renameCampaign(
                campaign: makeCampaign(name: "Summer"),
                base: makeCampaign(name: "Spring")
            )
            let stale = try await ledger.object.saveCampaign(
                campaign: makeCampaign(name: "Winter"),
                base: makeCampaign(name: "Spring")
            )
            let campaigns = try await ledger.object.fetchCampaigns()
            let links = try await ledger.object.fetchReminderLinks()
            let removed = try await ledger.object.removeCampaign(campaignId: "C1")
            let unlinked = try await ledger.object.removeReminderLink(campaignId: "C1")

            // Then
            guard case .saved = saved.sealedType(),
                  case .completed = linked.sealedType(),
                  case .saved = renamed.sealedType(),
                  case .conflict(let conflict) = stale.sealedType(),
                  case .completed = unlinked.sealedType(),
                  case .loaded(let loadedCampaigns) = campaigns.sealedType(),
                  case .loaded(let loadedLinks) = links.sealedType(),
                  case .removed(let removal) = removed.sealedType() else {
                Issue.record("有一個操作的結果不是預期的種類")
                return
            }
            #expect(conflict.value.current == makeCampaign(name: "Summer"))
            #expect(loadedCampaigns.value.campaigns == [makeCampaign(name: "Summer")])
            #expect(loadedLinks.value.links == [link])
            #expect(removal.value.eventIdentifier == "event-1")
        }
    }

    /// 驗證新增主檔後回傳整份目錄，重複的名稱回傳拒絕的原因，空白的新名稱回傳沒有變更
    ///
    /// - Throws: 呼叫共用物件失敗時丟出錯誤
    @Test
    func lookupLedger_各種寫入_回傳目錄或拒絕的原因() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let ledger = KotlinReference(environment.object.lookupLedger())
            let feeItem = SharedData.RawFeeItem(
                name: "Fee",
                calculation: "rate",
                rateBase: "chargedAmount",
                rounding: "unrounded",
                defaultValue: "0.015",
                appliesToNewOrders: true
            )
            let source = SharedData.RawOrderSource(
                name: "Shop",
                fees: [],
                acceptedPaymentMethods: []
            )

            // When
            let added = try await ledger.object.addFeeItem(feeItem: feeItem)
            let repeated = try await ledger.object.addFeeItem(feeItem: feeItem)
            let unchanged = try await ledger.object.renameItem(
                kind: .CATEGORY,
                oldName: "Bag",
                newName: " "
            )
            _ = try await ledger.object.addItem(
                kind: .CATEGORY,
                name: "Bag",
                isCardless: false,
                isBankTransfer: false
            )
            _ = try await ledger.object.addItem(
                kind: .ORDER_SOURCE,
                name: "Shop",
                isCardless: false,
                isBankTransfer: false
            )
            _ = try await ledger.object.updateOrderSource(
                base: source,
                edited: source,
                onCollision: .REFUSE
            )
            _ = try await ledger.object.addAcceptedPaymentMethod(
                orderSourceName: "Shop",
                name: "Card",
                isCardless: false,
                isBankTransfer: true
            )
            _ = try await ledger.object.applyPaymentMethodEdit(
                base: SharedData.RawPaymentMethod(
                    name: "Card",
                    isCardless: false,
                    isBankTransfer: true
                ),
                newName: "Transfer",
                isCardless: false,
                isBankTransfer: true
            )
            let counted = try await ledger.object.countOrders(paymentMethod: "Transfer")
            let read = try await ledger.object.fetchCatalog()
            _ = try await ledger.object.updateFeeItem(
                base: feeItem,
                edited: feeItem,
                onCollision: .MERGE_KEEPING_EXISTING
            )
            let removedFee = try await ledger.object.removeFeeItem(name: "Fee")
            let removedCategory = try await ledger.object.removeItem(kind: .CATEGORY, name: "Bag")

            // Then
            guard case .written(let addition) = added.sealedType(),
                  case .rejected(let rejection) = repeated.sealedType(),
                  case .unchanged = unchanged.sealedType(),
                  case .counted(let count) = counted.sealedType(),
                  case .written(let feeRemoval) = removedFee.sealedType(),
                  case .written(let categoryRemoval) = removedCategory.sealedType() else {
                Issue.record("有一個操作的結果不是預期的種類")
                return
            }
            #expect(addition.value.catalog.feeItems == [feeItem])
            #expect(addition.value.affectedOrders.isEmpty)
            #expect(rejection.value.reason == "nameAlreadyUsed")
            #expect(count.value.count == 0)
            #expect(read.failures.isEmpty)
            #expect(read.catalog.categories == ["Bag"])
            #expect(read.catalog.orderSources.map(\.name) == ["Shop"])
            #expect(read.catalog.paymentMethods.map(\.name) == ["Transfer"])
            #expect(feeRemoval.value.catalog.feeItems.isEmpty)
            #expect(categoryRemoval.value.catalog.categories.isEmpty)
        }
    }

    /// 驗證快照不受之後的寫入影響，照片檔不見時指出訂單，補回後檢查通過
    ///
    /// - Throws: 呼叫共用物件或存取檔案失敗時丟出錯誤
    @Test
    func ledgerInspector_照片檔不見_指出訂單並可以補回() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let ledger = KotlinReference(environment.object.orderLedger())
            let inspector = KotlinReference(environment.object.ledgerInspector())
            let photo = Data([1, 2, 3])
            let photoPath = try stagePhoto(photo, in: ledger.object.photoStagingDirectory)
            _ = try await ledger.object.createOrder(
                order: SharedData.StagedOrder(
                    order: .fixture(id: "A1"),
                    stagedPhotoPaths: [photoPath]
                )
            )
            guard case .loaded(let loaded) = try await inspector.object.takeSnapshot().sealedType(),
                  case .loaded(let photos) = try await ledger.object.fetchOrderPhotos(orderId: "A1")
                      .sealedType() else {
                Issue.record("讀不到剛寫入的訂單")
                return
            }
            let snapshot = loaded.value.snapshot
            let storedPhoto = try #require(photos.value.photos.first)
            _ = try await ledger.object.createOrder(
                order: SharedData.StagedOrder(order: .fixture(id: "A2"), stagedPhotoPaths: [])
            )
            try FileManager.default.removeItem(atPath: storedPhoto.path)

            // When
            let damaged = try await inspector.object.checkPhotos(snapshot: snapshot, check: .SIZE)
            let restoringPath = try stagePhoto(photo, in: inspector.object.photoStagingDirectory)
            let restored = try await inspector.object.restorePhoto(
                sha256: storedPhoto.sha256,
                stagingPath: restoringPath
            )
            let intact = try await inspector.object.checkPhotos(snapshot: snapshot, check: .CONTENT)
            let report = try await inspector.object.report(snapshot: snapshot, damagedPhotos: [])
            let quickCheck = try await inspector.object.quickCheck()
            let allPhotos = try await inspector.object.fetchPhotos(
                orderId: "A1",
                excludedHashes: []
            )
            let otherPhotos = try await inspector.object.fetchPhotos(
                orderId: "A1",
                excludedHashes: [storedPhoto.sha256]
            )

            // Then
            guard case .checked(let damagedCheck) = damaged.sealedType(),
                  case .completed = restored.sealedType(),
                  case .checked(let intactCheck) = intact.sealedType(),
                  case .loaded(let loadedPhotos) = allPhotos.sealedType(),
                  case .loaded(let loadedOtherPhotos) = otherPhotos.sealedType() else {
                Issue.record("有一個操作的結果不是預期的種類")
                return
            }
            #expect(damagedCheck.value.damagedPhotos.map(\.orderId) == ["A1"])
            #expect(intactCheck.value.damagedPhotos.isEmpty)
            #expect(snapshot.orderCount == 1)
            #expect(snapshot.orders(ids: ["A1", "A2"]).map(\.id) == ["A1"])
            #expect(snapshot.photoHashes(orderId: "A1") == [storedPhoto.sha256])
            #expect(!snapshot.fieldHashes(entity: "order", key: "A1").isEmpty)
            #expect(report.checksum != nil)
            #expect(report.records.map(\.key) == ["A1"])
            #expect(quickCheck == .PASSED)
            #expect(loadedPhotos.value.photos.map(\.sha256) == [storedPhoto.sha256])
            #expect(loadedOtherPhotos.value.photos.isEmpty)
        }
    }

    /// 驗證影子期與落地的紀錄都能從遷移狀態讀回
    ///
    /// - Throws: 呼叫共用物件失敗時丟出錯誤
    @Test
    func journals_記錄影子期與落地_遷移狀態讀得到() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let shadow = KotlinReference(environment.object.shadowJournal())
            let landing = KotlinReference(environment.object.landingJournal())
            let finding = SharedMigration.MigrationFinding(
                code: "shadowMismatch",
                entity: "order",
                reference: "A1",
                detail: "chargedAmount"
            )

            // When
            let results = [
                try await shadow.object.recordStart(),
                try await shadow.object.recordWrite(finding: nil),
                try await shadow.object.recordComparison(outcome: .MISMATCHED, findings: [finding]),
                try await shadow.object.recordFormulaCheck(findings: []),
                try await landing.object.recordRemovals(findings: [finding]),
                try await landing.object.recordAlignment(
                    insertedCount: 1,
                    updatedCount: 2,
                    removedCount: 3,
                    backupName: "landing-1"
                ),
            ]
            let attempt = try await landing.object.recordAttempt(
                plannedBackupName: "landing-1",
                switchedAtEpochMillis: 2_000
            )
            let isStopRecorded = try await landing.object.recordStop(
                stop: SharedMigration.LandingStop(code: "photosMissing", orderIds: ["A1", "A2"])
            )
            let runningStatus = try #require(
                try await environment.object.migrationLedger().status()
            )
            let isFinished = try await landing.object.finish(landedAtEpochMillis: 3_000)
            let finishedStatus = try #require(
                try await environment.object.migrationLedger().status()
            )

            // Then
            #expect(results == [true, true, true, true, true, true])
            #expect(attempt?.backupName == "landing-1")
            #expect(runningStatus.shadow.startedAtEpochMillis == 1_700_000_000_000)
            #expect(runningStatus.shadow.writeCount == 1)
            #expect(runningStatus.shadow.mismatchCount == 1)
            #expect(runningStatus.shadow.lastCheckOutcome == .MISMATCHED)
            #expect(runningStatus.isRebuildPending)
            #expect(runningStatus.formula.checkCount == 1)
            #expect(isStopRecorded)
            #expect(runningStatus.landing.attemptCount == 1)
            #expect(runningStatus.landing.stop?.code == "photosMissing")
            #expect(runningStatus.landing.stop?.orderIds == ["A1", "A2"])
            #expect(runningStatus.lastAlignment?.removedCount == 3)
            #expect(runningStatus.issues.map(\.code) == ["shadowMismatch"])
            #expect(isFinished)
            #expect(finishedStatus.landing.attemptCount == 0)
            #expect(finishedStatus.landing.stop == nil)
            #expect(finishedStatus.landedAtEpochMillis == 3_000)
        }
    }

    /// 驗證切換後的紀錄都能從遷移狀態讀回；匯入沒有完成時不記錄切換
    ///
    /// - Throws: 呼叫共用物件失敗時丟出錯誤
    @Test
    func sharedPrimaryJournal_記錄比對與對齊_遷移狀態讀得到() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let journal = KotlinReference(environment.object.sharedPrimaryJournal())
            let finding = SharedMigration.MigrationFinding(
                code: "shadowMismatch",
                entity: "order",
                reference: "A1",
                detail: "chargedAmount"
            )

            // When
            let isSwitchRecorded = try await journal.object.recordSwitch(
                switchedAtEpochMillis: 2_000,
                checksum: nil
            )
            let record = try await journal.object.recordComparison(
                outcome: .MISMATCHED,
                findings: [finding],
                plannedBackupName: "alignment-1"
            )
            let runningStatus = try #require(
                try await environment.object.migrationLedger().status()
            )
            let isFinished = try await journal.object.finishAlignment(
                orderIdsMissingPhotos: ["A1", "A2"]
            )
            let finishedStatus = try #require(
                try await environment.object.migrationLedger().status()
            )

            // Then
            #expect(!isSwitchRecorded)
            #expect(record?.backupName == "alignment-1")
            #expect(runningStatus.primarySwitchedAtEpochMillis == nil)
            #expect(runningStatus.shadow.mismatchCount == 1)
            #expect(!runningStatus.isRebuildPending)
            #expect(runningStatus.alignmentBackupName == "alignment-1")
            #expect(runningStatus.issues.map(\.code) == ["shadowMismatch"])
            #expect(isFinished)
            #expect(finishedStatus.alignmentBackupName == nil)
            #expect(finishedStatus.orderIdsMissingPhotos == ["A1", "A2"])
        }
    }

    /// 驗證幣別清單的快取可以由 Swift 取代並讀回
    ///
    /// - Throws: 呼叫共用物件失敗時丟出錯誤
    @Test
    func currencyLedger_取代快取_讀回代碼與更新時間() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let ledger = KotlinReference(environment.object.currencyLedger())

            // When
            let written = try await ledger.object.replaceAll(
                codes: ["USD", "JPY"],
                updatedAtEpochMillis: 1_001
            )
            let read = try await ledger.object.fetch()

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

    /// 驗證共用模組的公式可以計算 Swift 交出的訂單，讀不懂的金額以結果回報
    ///
    /// - Throws: 呼叫共用物件失敗時丟出錯誤
    @Test
    func formulaReconciliation_一筆訂單_回傳每一項結果() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let reconciliation = environment.object.formulaReconciliation()
            let order = SharedData.RawOrder.fixture(id: "A1")

            // When
            let evaluated = reconciliation.evaluateOrder(order: order)
            let failed = reconciliation.evaluateOrder(
                order: .fixture(id: "A2", chargedAmount: "abc")
            )

            // Then
            guard case .evaluated(let orderResult) = evaluated.sealedType(),
                  case .failed(let failure) = failed.sealedType() else {
                Issue.record("有一個操作的結果不是預期的種類")
                return
            }
            let profit = orderResult.value.values.first { $0.name == "profit" }
            #expect(profit?.value == "400")
            #expect(failure.value.failure.field == "chargedAmount")
        }
    }

    /// 驗證資料庫沒有開啟時以結果回報，不會丟出錯誤或終止
    ///
    /// - Throws: 呼叫共用物件或刪除目錄失敗時丟出錯誤
    @Test
    func orderLedger_資料庫沒有開啟_回傳無法使用() async throws {
        // Given
        let directory = try TemporaryLedgerDirectory()
        let environment = SharedLedgerTestSupport.makeEnvironment(in: directory)

        // When
        let result = try await environment.orderLedger().fetchOrders()

        // Then
        guard case .failed(let failed) = result.sealedType() else {
            Issue.record("沒有開啟資料庫卻讀取成功")
            return
        }
        #expect(failed.value.failure.kind == .DATABASE_UNAVAILABLE)
        try await environment.close()
        try directory.remove()
    }
}

// MARK: - Private Method

private extension SharedLedgerBridgeTests {

    /// 把照片放進暫存目錄
    ///
    /// - Parameters:
    ///   - photo: 照片的內容
    ///   - directory: 共用模組指定的暫存目錄
    /// - Returns: 暫存檔的路徑
    /// - Throws: 建立目錄或寫入檔案失敗時丟出錯誤
    func stagePhoto(_ photo: Data, in directory: String) throws -> String {
        let directoryURL = URL(filePath: directory)
        try FileManager.default.createDirectory(
            at: directoryURL,
            withIntermediateDirectories: true
        )
        let fileURL = directoryURL.appending(path: UUID().uuidString)
        try photo.write(to: fileURL)
        return fileURL.path
    }

    /// 建立編號固定的進行中開團
    ///
    /// - Parameter name: 開團名稱
    /// - Returns: 開團
    func makeCampaign(name: String) -> SharedData.RawCampaign {
        SharedData.RawCampaign(
            id: "C1",
            name: name,
            openDateEpochMillis: 1_000,
            closeDateEpochMillis: nil,
            status: "ongoing",
            settledDateEpochMillis: nil,
            notes: ""
        )
    }
}
