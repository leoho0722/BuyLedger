//
//  LookupMirrorTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// `LookupMirror` 的單元測試
struct LookupMirrorTests {

    /// 驗證每一個寫入都以相同的參數只在主要來源執行一次
    ///
    /// - Parameters:
    ///   - operation: 要執行的寫入
    ///   - direction: 以哪一個資料庫為主
    /// - Throws: 建立或刪除暫存目錄失敗、或寫入失敗時丟出錯誤
    @Test(arguments: WriteOperation.allCases, MirrorDirection.allCases)
    func service_每一個寫入_以相同的參數只寫主要來源(
        operation: WriteOperation,
        direction: MirrorDirection
    ) async throws {
        try await SharedLedgerTestSupport.withMirroring(direction: direction) { mirroring, _ in
            // Given
            let log = EventLog()
            let mirror = LookupMirror(
                pair: MirroredPair(
                    legacy: makeService("SwiftData", log: log),
                    shared: makeService("共用", log: log),
                    mirroring: mirroring
                )
            )

            // When
            try await operation.perform(with: mirror.service)
            await mirroring.coordinator.waitUntilIdle()

            // Then
            #expect(log.events == ["\(direction.storeNames[0]) \(operation.event)"])
        }
    }

    /// 驗證主要來源寫入失敗時丟出原本的錯誤，不改用另一個資料庫
    ///
    /// - Parameters:
    ///   - operation: 要執行的寫入
    ///   - direction: 以哪一個資料庫為主
    /// - Throws: 建立或刪除暫存目錄失敗時丟出錯誤
    @Test(arguments: WriteOperation.allCases, MirrorDirection.allCases)
    func service_主要來源失敗_丟出原本的錯誤(
        operation: WriteOperation,
        direction: MirrorDirection
    ) async throws {
        try await SharedLedgerTestSupport.withMirroring(direction: direction) { mirroring, _ in
            // Given
            let log = EventLog()
            let failure = SharedLedgerError.failed(diagnosticCode: "primaryFailed")
            let mirror = LookupMirror(
                pair: MirroredPair(
                    legacy: makeService(
                        "SwiftData",
                        log: log,
                        failure: direction == .beforeSwitch ? failure : nil
                    ),
                    shared: makeService(
                        "共用",
                        log: log,
                        failure: direction == .afterSwitch ? failure : nil
                    ),
                    mirroring: mirroring
                )
            )

            // When
            let error = await #expect(throws: (any Error).self) {
                try await operation.perform(with: mirror.service)
            }
            await mirroring.coordinator.waitUntilIdle()

            // Then
            #expect((error as? any MirroredOperationError)?.resultCode == "primaryFailed")
            #expect(log.events == ["\(direction.storeNames[0]) \(operation.event)"])
        }
    }

    // spectra-scenario: primary-store-switch / Reading after the switch
    /// 驗證讀取目錄與計算訂單數都只使用主要來源
    ///
    /// - Parameter direction: 以哪一個資料庫為主
    /// - Throws: 建立或刪除暫存目錄失敗、或讀取失敗時丟出錯誤
    @Test(arguments: MirrorDirection.allCases)
    func service_讀取_只使用主要來源(direction: MirrorDirection) async throws {
        try await SharedLedgerTestSupport.withMirroring(direction: direction) { mirroring, _ in
            // Given
            let log = EventLog()
            let mirror = LookupMirror(
                pair: MirroredPair(
                    legacy: makeService("SwiftData", log: log),
                    shared: makeService("共用", log: log),
                    mirroring: mirroring
                )
            )

            // When
            _ = await mirror.service.fetchCatalog()
            _ = try await mirror.service.countOrders("轉帳")
            await mirroring.coordinator.waitUntilIdle()

            // Then
            let primaryName = direction.storeNames[0]
            #expect(log.events == ["\(primaryName) fetchCatalog", "\(primaryName) countOrders(轉帳)"])
        }
    }

    /// 驗證讀取探針比較兩邊讀出的目錄、讀取失敗的種類與訂單數
    ///
    /// - Parameter comparison: 共用資料庫讀出的內容與預期的結果
    /// - Throws: 建立或刪除暫存目錄失敗、或讀取失敗時丟出錯誤
    @Test(arguments: [
        ReadComparison(
            testDescription: "內容與順序都相同",
            paymentMethods: ["轉帳", "現金"],
            failedKinds: [],
            orderCounts: ["轉帳": 1, "現金": 2],
            expectedFieldNames: [[], []]
        ),
        ReadComparison(
            testDescription: "付款方式的順序不同",
            paymentMethods: ["現金", "轉帳"],
            failedKinds: [],
            orderCounts: ["轉帳": 1, "現金": 2],
            expectedFieldNames: [["paymentMethods"], ["count"]]
        ),
        ReadComparison(
            testDescription: "有一種主檔讀取失敗",
            paymentMethods: ["轉帳", "現金"],
            failedKinds: [.feeItem],
            orderCounts: ["轉帳": 1, "現金": 2],
            expectedFieldNames: [["failedKinds"], []]
        ),
        ReadComparison(
            testDescription: "訂單數不同",
            paymentMethods: ["轉帳", "現金"],
            failedKinds: [],
            orderCounts: ["轉帳": 1, "現金": 3],
            expectedFieldNames: [[], ["count"]]
        ),
    ])
    func readProbes_兩邊讀出的內容_回報是否相同(comparison: ReadComparison) async throws {
        try await SharedLedgerTestSupport.withMirroring { mirroring, _ in
            // Given
            let mirror = LookupMirror(
                pair: MirroredPair(
                    legacy: makeReadingService(
                        paymentMethods: ["轉帳", "現金"],
                        failedKinds: [],
                        orderCounts: ["轉帳": 1, "現金": 2]
                    ),
                    shared: makeReadingService(
                        paymentMethods: comparison.paymentMethods,
                        failedKinds: comparison.failedKinds,
                        orderCounts: comparison.orderCounts
                    ),
                    mirroring: mirroring
                )
            )

            // When
            var outcomes: [MirroredWriteOutcome] = []
            for probe in mirror.readProbes {
                let compareSecondary = try await probe.readPrimary()
                outcomes.append(await compareSecondary())
            }

            // Then
            #expect(mirror.readProbes.map(\.operationName) == ["fetchCatalog", "countOrders"])
            #expect(outcomes == comparison.expectedOutcomes)
        }
    }
}

// MARK: - Nested Types

extension LookupMirrorTests {

    /// `LookupService` 的寫入
    enum WriteOperation: String, CaseIterable, Sendable {

        /// 新增主檔
        case addItem

        /// 刪除主檔
        case removeItem

        /// 主檔改名
        case renameItem

        /// 編輯付款方式
        case applyPaymentMethodEdit

        /// 新增費用項目
        case addFeeItem

        /// 刪除費用項目
        case removeFeeItem

        /// 編輯費用項目
        case updateFeeItem

        /// 編輯訂單來源
        case updateOrderSource

        /// 在訂單來源新增付款方式
        case addAcceptedPaymentMethod
    }

    /// 一組共用資料庫讀出的內容；SwiftData 固定讀出「轉帳」1 筆與「現金」2 筆
    struct ReadComparison: CustomTestStringConvertible, Sendable {

        /// 顯示在測試結果的說明
        let testDescription: String

        /// 依順序的付款方式
        let paymentMethods: [String]

        /// 讀取失敗的種類
        let failedKinds: Set<LookupCatalogKind>

        /// 各付款方式的訂單數
        let orderCounts: [String: Int]

        /// 每個探針預期不同的欄位，沒有不同時是空的
        let expectedFieldNames: [[String]]
    }
}

private extension LookupMirrorTests.WriteOperation {

    /// 執行後預期記下的事件
    var event: String {
        switch self {
        case .addItem:
            return "addItem(paymentMethod,轉帳,false,true)"

        case .removeItem:
            return "removeItem(orderSource,官網)"

        case .renameItem:
            return "renameItem(reconciliationStatus,待對帳,未對帳)"

        case .applyPaymentMethodEdit:
            return "applyPaymentMethodEdit(轉帳,匯款,true,false)"

        case .addFeeItem:
            return "addFeeItem(稅金)"

        case .removeFeeItem:
            return "removeFeeItem(稅金)"

        case .updateFeeItem:
            return "updateFeeItem(稅金,關稅,mergeUsingEdited)"

        case .updateOrderSource:
            return "updateOrderSource(官網,門市,merge)"

        case .addAcceptedPaymentMethod:
            return "addAcceptedPaymentMethod(官網,轉帳,false,true)"
        }
    }

    /// 執行這個寫入
    ///
    /// - Parameter service: 要呼叫的主檔 Service
    /// - Throws: Service 丟出的錯誤
    func perform(with service: LookupService) async throws(PersistenceError) {
        let transfer = LookupItemAddition(
            name: "轉帳",
            flags: PaymentMethodFlags(isCardless: false, isBankTransfer: true)
        )
        switch self {
        case .addItem:
            _ = try await service.addItem(.paymentMethod, transfer)

        case .removeItem:
            _ = try await service.removeItem(.orderSource, "官網")

        case .renameItem:
            _ = try await service.renameItem(
                .reconciliationStatus,
                LookupItemRename(oldName: "待對帳", newName: "未對帳")
            )

        case .applyPaymentMethodEdit:
            _ = try await service.applyPaymentMethodEdit(
                "轉帳",
                "匯款",
                PaymentMethodFlags(isCardless: true, isBankTransfer: false)
            )

        case .addFeeItem:
            _ = try await service.addFeeItem(.fixture(name: "稅金"))

        case .removeFeeItem:
            _ = try await service.removeFeeItem("稅金")

        case .updateFeeItem:
            _ = try await service.updateFeeItem("稅金", .fixture(name: "關稅"), .mergeUsingEdited)

        case .updateOrderSource:
            _ = try await service.updateOrderSource("官網", .fixture(name: "門市"), .merge)

        case .addAcceptedPaymentMethod:
            _ = try await service.addAcceptedPaymentMethod("官網", transfer)
        }
    }
}

private extension LookupMirrorTests.ReadComparison {

    /// 每個探針預期的比較結果
    var expectedOutcomes: [MirroredWriteOutcome] {
        expectedFieldNames.map { fieldNames in
            guard !fieldNames.isEmpty else {
                return .same
            }
            return .different(
                ReturnedContentDifference(
                    legacyCode: "succeeded",
                    sharedCode: "succeeded",
                    fieldNames: fieldNames
                )
            )
        }
    }
}

// MARK: - Private Method

private extension LookupMirrorTests {

    /// 建立只記下呼叫內容的主檔 Service，寫入都交回空的目錄
    ///
    /// - Parameters:
    ///   - name: 記在每個事件前面的名稱
    ///   - log: 記下呼叫的地方
    ///   - failure: 每次寫入都丟出的錯誤，`nil` 時成功
    /// - Returns: 主檔 Service
    func makeService(
        _ name: String,
        log: EventLog,
        failure: SharedLedgerError? = nil
    ) -> LookupService {
        let write: @Sendable (String) throws(PersistenceError) -> LookupCatalog = { event in
            log.append("\(name) \(event)")
            if let failure {
                throw .saveFailed(underlying: failure)
            }
            return LookupCatalog()
        }
        let describe: @Sendable (LookupItemAddition) -> String = { addition in
            "\(addition.name),\(addition.flags.isCardless),\(addition.flags.isBankTransfer)"
        }
        return LookupService(
            fetchCatalog: {
                log.append("\(name) fetchCatalog")
                return LookupCatalogReadResult(catalog: LookupCatalog(), failedKinds: [])
            },
            addItem: { kind, addition throws(PersistenceError) in
                try write("addItem(\(kind),\(describe(addition)))")
            },
            removeItem: { kind, itemName throws(PersistenceError) in
                try write("removeItem(\(kind),\(itemName))")
            },
            renameItem: { kind, rename throws(PersistenceError) in
                try write("renameItem(\(kind),\(rename.oldName),\(rename.newName))")
            },
            countOrders: { paymentMethod in
                log.append("\(name) countOrders(\(paymentMethod))")
                return 0
            },
            applyPaymentMethodEdit: { originalName, newName, flags throws(PersistenceError) in
                let edited = describe(LookupItemAddition(name: newName, flags: flags))
                return PaymentMethodEditResult(
                    catalog: try write("applyPaymentMethodEdit(\(originalName),\(edited))"),
                    affectedOrders: []
                )
            },
            addFeeItem: { feeItem throws(PersistenceError) in
                let catalog = try write("addFeeItem(\(feeItem.name))")
                return .written(FeeItemWriteResult(catalog: catalog, affectedOrders: []))
            },
            removeFeeItem: { feeItemName throws(PersistenceError) in
                try write("removeFeeItem(\(feeItemName))")
            },
            updateFeeItem: { originalName, edited, onCollision throws(PersistenceError) in
                let catalog = try write(
                    "updateFeeItem(\(originalName),\(edited.name),\(onCollision))"
                )
                return .written(FeeItemWriteResult(catalog: catalog, affectedOrders: []))
            },
            updateOrderSource: { originalName, edited, onCollision throws(PersistenceError) in
                .written(
                    try write("updateOrderSource(\(originalName),\(edited.name),\(onCollision))")
                )
            },
            addAcceptedPaymentMethod: { orderSourceName, addition throws(PersistenceError) in
                try write("addAcceptedPaymentMethod(\(orderSourceName),\(describe(addition)))")
            }
        )
    }

    /// 建立讀出固定內容的主檔 Service
    ///
    /// - Parameters:
    ///   - paymentMethods: 依順序的付款方式
    ///   - failedKinds: 讀取失敗的種類
    ///   - orderCounts: 各付款方式的訂單數
    /// - Returns: 主檔 Service
    func makeReadingService(
        paymentMethods: [String],
        failedKinds: Set<LookupCatalogKind>,
        orderCounts: [String: Int]
    ) -> LookupService {
        var service = makeService("讀取", log: EventLog())
        service.fetchCatalog = {
            LookupCatalogReadResult(
                catalog: LookupCatalog(
                    paymentMethods: paymentMethods.map { .withoutFlags(name: $0) }
                ),
                failedKinds: failedKinds
            )
        }
        service.countOrders = { orderCounts[$0] ?? 0 }
        return service
    }
}
