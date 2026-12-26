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

    /// 驗證每一個寫入都以相同的參數先後在兩邊各執行一次，結果相同時照樣記錄
    ///
    /// - Parameters:
    ///   - operation: 要執行的寫入
    ///   - direction: 雙寫的方向
    /// - Throws: 建立或刪除暫存目錄失敗、或寫入失敗時丟出錯誤
    @Test(arguments: WriteOperation.allCases, MirrorDirection.allCases)
    func service_每一個寫入_兩邊以相同的參數各執行一次(
        operation: WriteOperation,
        direction: MirrorDirection
    ) async throws {
        try await SharedLedgerTestSupport.withMirroring(direction: direction) { mirroring, writes in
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
            #expect(log.events == direction.storeNames.map { "\($0) \(operation.event)" })
            #expect(
                writes.entries
                    == [MirroredWriteLog.Entry(operationName: operation.rawValue, outcome: .same)]
            )
        }
    }

    /// 驗證共用資料庫每次都失敗時，呼叫端照樣成功，並記下失敗的代碼
    ///
    /// - Parameter operation: 要執行的寫入
    /// - Throws: 建立或刪除暫存目錄失敗、或寫入失敗時丟出錯誤
    @Test(arguments: WriteOperation.allCases)
    func service_共用資料庫失敗_呼叫端不受影響(operation: WriteOperation) async throws {
        try await SharedLedgerTestSupport.withMirroring { mirroring, writes in
            // Given
            let log = EventLog()
            let failure = SharedLedgerError.failed(diagnosticCode: "SQLITE_FULL")
            let mirror = LookupMirror(
                pair: MirroredPair(
                    legacy: makeService("SwiftData", log: log),
                    shared: makeService("共用", log: log, failure: failure),
                    mirroring: mirroring
                )
            )

            // When
            try await operation.perform(with: mirror.service)
            await mirroring.coordinator.waitUntilIdle()

            // Then
            let difference = ReturnedContentDifference(
                legacyCode: "succeeded",
                sharedCode: "SQLITE_FULL",
                fieldNames: []
            )
            #expect(
                writes.entries == [
                    MirroredWriteLog.Entry(
                        operationName: operation.rawValue,
                        outcome: .different(difference)
                    ),
                ]
            )
        }
    }

    /// 驗證 SwiftData 寫入失敗時不在共用資料庫執行，呼叫端收到原本的錯誤
    ///
    /// - Parameter operation: 要執行的寫入
    /// - Throws: 建立或刪除暫存目錄失敗時丟出錯誤
    @Test(arguments: WriteOperation.allCases)
    func service_SwiftData失敗_不在共用資料庫執行(operation: WriteOperation) async throws {
        try await SharedLedgerTestSupport.withMirroring { mirroring, writes in
            // Given
            let log = EventLog()
            let failure = SharedLedgerError.failed(diagnosticCode: "primaryFailed")
            let mirror = LookupMirror(
                pair: MirroredPair(
                    legacy: makeService("SwiftData", log: log, failure: failure),
                    shared: makeService("共用", log: log),
                    mirroring: mirroring
                )
            )

            // When
            let error = await #expect(throws: PersistenceError.self) {
                try await operation.perform(with: mirror.service)
            }
            await mirroring.coordinator.waitUntilIdle()

            // Then
            #expect(error?.resultCode == "primaryFailed")
            #expect(log.events == ["SwiftData \(operation.event)"])
            #expect(writes.entries == [])
        }
    }

    /// 驗證兩邊回報的結果不同時指出哪裡不同，呼叫端拿到 SwiftData 的結果
    ///
    /// - Parameter comparison: 兩邊的結果與預期的比較
    /// - Throws: 建立或刪除暫存目錄失敗、或寫入失敗時丟出錯誤
    @Test(arguments: ResultComparison.allCases)
    func updateFeeItem_兩邊的結果_指出不同的地方(comparison: ResultComparison) async throws {
        try await SharedLedgerTestSupport.withMirroring { mirroring, writes in
            // Given
            var primary = makeService("SwiftData", log: EventLog())
            primary.updateFeeItem = { _, _, _ in comparison.primary }
            var secondary = makeService("共用", log: EventLog())
            secondary.updateFeeItem = { _, _, _ in comparison.secondary }
            let mirror = LookupMirror(
                pair: MirroredPair(legacy: primary, shared: secondary, mirroring: mirroring)
            )

            // When
            let outcome = try await mirror.service.updateFeeItem("稅金", .fixture(), .refuse)
            await mirroring.coordinator.waitUntilIdle()

            // Then
            #expect(outcome == comparison.primary)
            #expect(
                writes.entries == [
                    MirroredWriteLog.Entry(
                        operationName: "updateFeeItem",
                        outcome: comparison.expectedDifference.map { .different($0) } ?? .same
                    ),
                ]
            )
        }
    }

    /// 驗證只有一邊認為沒有改變時記為不同
    ///
    /// - Throws: 建立或刪除暫存目錄失敗、或寫入失敗時丟出錯誤
    @Test
    func service_只有一邊沒有寫入_記為不同() async throws {
        try await SharedLedgerTestSupport.withMirroring { mirroring, writes in
            // Given
            var primary = makeService("SwiftData", log: EventLog())
            primary.renameItem = { _, _ in nil }
            primary.applyPaymentMethodEdit = { _, _, _ in nil }
            let mirror = LookupMirror(
                pair: MirroredPair(
                    legacy: primary,
                    shared: makeService("共用", log: EventLog()),
                    mirroring: mirroring
                )
            )

            // When
            let catalog = try await mirror.service.renameItem(
                .category,
                LookupItemRename(oldName: "衣服", newName: "服飾")
            )
            let edit = try await mirror.service.applyPaymentMethodEdit("轉帳", "匯款", .none)
            await mirroring.coordinator.waitUntilIdle()

            // Then
            let difference = ReturnedContentDifference(
                legacyCode: "unchanged",
                sharedCode: "succeeded",
                fieldNames: []
            )
            #expect(catalog == nil)
            #expect(edit == nil)
            #expect(
                writes.entries == [
                    MirroredWriteLog.Entry(
                        operationName: "renameItem",
                        outcome: .different(difference)
                    ),
                    MirroredWriteLog.Entry(
                        operationName: "applyPaymentMethodEdit",
                        outcome: .different(difference)
                    ),
                ]
            )
        }
    }

    // spectra-scenario: shadow-dual-write / Reading after the switch
    /// 驗證讀取目錄與計算訂單數都只使用主要來源
    ///
    /// - Parameter direction: 雙寫的方向
    /// - Throws: 建立或刪除暫存目錄失敗、或讀取失敗時丟出錯誤
    @Test(arguments: MirrorDirection.allCases)
    func service_讀取_只使用主要來源(direction: MirrorDirection) async throws {
        try await SharedLedgerTestSupport.withMirroring(direction: direction) { mirroring, writes in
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
            #expect(writes.entries == [])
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

    /// `LookupService` 的寫入，原始值是寫進問題紀錄的操作名稱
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

    /// 兩邊回報的費用項目寫入結果，與預期的比較
    struct ResultComparison: CustomTestStringConvertible, Sendable {

        /// 顯示在測試結果的說明
        let testDescription: String

        /// SwiftData 的結果
        let primary: FeeItemWriteOutcome

        /// 共用資料庫的結果
        let secondary: FeeItemWriteOutcome

        /// 預期不同的地方，相同時為 `nil`
        let expectedDifference: ReturnedContentDifference?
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

private extension LookupMirrorTests.ResultComparison {

    /// 各種相同與不同的結果
    static var allCases: [Self] {
        [
            Self(
                testDescription: "目錄與訂單都相同",
                primary: written(),
                secondary: written(),
                expectedDifference: nil
            ),
            Self(
                testDescription: "改寫的訂單只有順序不同",
                primary: written(),
                secondary: written(orders: [("A2", "轉帳"), ("A1", "轉帳")]),
                expectedDifference: nil
            ),
            Self(
                testDescription: "改寫後的訂單內容不同",
                primary: written(),
                secondary: written(orders: [("A1", "轉帳"), ("A2", "現金")]),
                expectedDifference: difference(in: "affectedOrders.paymentMethod")
            ),
            Self(
                testDescription: "類別的順序不同",
                primary: written(),
                secondary: written { $0.categories = ["鞋子", "衣服"] },
                expectedDifference: difference(in: "categories")
            ),
            Self(
                testDescription: "付款方式的旗標不同",
                primary: written(),
                secondary: written { $0.paymentMethods = [.withoutFlags(name: "轉帳")] },
                expectedDifference: difference(in: "paymentMethods")
            ),
            Self(
                testDescription: "訂單來源的費用不同",
                primary: written(),
                secondary: written {
                    $0.orderSourceInfos = [
                        .fixture(name: "官網", fees: [FeeItemValue(feeItemName: "稅金", value: 2)]),
                    ]
                },
                expectedDifference: difference(in: "orderSources")
            ),
            Self(
                testDescription: "少一個對帳狀態",
                primary: written(),
                secondary: written { $0.reconciliationStatuses = [] },
                expectedDifference: difference(in: "reconciliationStatuses")
            ),
            Self(
                testDescription: "費用項目的預設值不同",
                primary: written(),
                secondary: written { $0.feeItems = [.fixture(name: "稅金", defaultValue: 2)] },
                expectedDifference: difference(in: "feeItems")
            ),
            Self(
                testDescription: "只有一邊被拒絕",
                primary: written(),
                secondary: .rejected(.nameAlreadyUsed),
                expectedDifference: ReturnedContentDifference(
                    legacyCode: "succeeded",
                    sharedCode: "rejected.nameAlreadyUsed",
                    fieldNames: []
                )
            ),
            Self(
                testDescription: "被拒絕的原因不同",
                primary: .rejected(.invalidValue(.emptyName)),
                secondary: .rejected(.nameAlreadyUsed),
                expectedDifference: ReturnedContentDifference(
                    legacyCode: "rejected.emptyName",
                    sharedCode: "rejected.nameAlreadyUsed",
                    fieldNames: []
                )
            ),
            Self(
                testDescription: "被拒絕的原因相同，名稱不同",
                primary: .rejected(.calculationLocked(referencingOrderSources: ["官網"])),
                secondary: .rejected(.calculationLocked(referencingOrderSources: ["門市"])),
                expectedDifference: ReturnedContentDifference(
                    legacyCode: "rejected.calculationLocked",
                    sharedCode: "rejected.calculationLocked",
                    fieldNames: ["rejection"]
                )
            ),
        ]
    }

    /// 建立已寫入的結果
    ///
    /// - Parameters:
    ///   - orders: 依順序的訂單編號與付款方式
    ///   - update: 修改固定目錄的內容
    /// - Returns: 已寫入的結果
    static func written(
        orders: [(id: String, paymentMethod: String)] = [("A1", "轉帳"), ("A2", "轉帳")],
        updating update: (inout LookupCatalog) -> Void = { _ in }
    ) -> FeeItemWriteOutcome {
        var catalog = LookupCatalog(
            orderSourceInfos: [
                .fixture(name: "官網", fees: [FeeItemValue(feeItemName: "稅金", value: 1)]),
            ],
            categories: ["衣服", "鞋子"],
            paymentMethods: [
                PaymentMethodInfo(name: "轉帳", isCardless: false, isBankTransfer: true),
            ],
            reconciliationStatuses: ["待對帳"],
            feeItems: [.fixture(name: "稅金", defaultValue: 1)]
        )
        update(&catalog)
        return .written(
            FeeItemWriteResult(
                catalog: catalog,
                affectedOrders: orders.map { id, paymentMethod in
                    OrderServiceTestSupport.makeOrder(id: id, paymentMethod: paymentMethod)
                }
            )
        )
    }

    /// 兩邊都已寫入、只有一個欄位不同
    ///
    /// - Parameter fieldName: 不同的欄位
    /// - Returns: 不同的地方
    static func difference(in fieldName: String) -> ReturnedContentDifference {
        ReturnedContentDifference(
            legacyCode: "succeeded",
            sharedCode: "succeeded",
            fieldNames: [fieldName]
        )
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
