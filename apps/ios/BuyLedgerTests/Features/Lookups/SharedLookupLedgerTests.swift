//
//  SharedLookupLedgerTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import Foundation
import Testing

@testable import BuyLedger

/// 共用模組主檔讀寫入口的測試，使用真的共用資料庫
struct SharedLookupLedgerTests {

    /// 驗證新增與刪除主檔後讀回目前的目錄，付款方式保留旗標
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func addItem_四種主檔_讀回相同的目錄() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let service = SharedLookupTestAccess(environment: environment).service
            let flags = PaymentMethodFlags(isCardless: false, isBankTransfer: true)

            // When
            _ = try await service.addItem(.category, addition("衣服"))
            _ = try await service.addItem(.category, addition("鞋子"))
            _ = try await service.addItem(.orderSource, addition("官網"))
            _ = try await service.addItem(.reconciliationStatus, addition("待對帳"))
            let written = try await service.addItem(
                .paymentMethod,
                LookupItemAddition(name: "轉帳", flags: flags)
            )
            let removed = try await service.removeItem(.category, "鞋子")
            let read = await service.fetchCatalog()

            // Then
            var expected = LookupCatalog(
                orderSourceInfos: [.fixture(name: "官網")],
                categories: ["衣服", "鞋子"],
                paymentMethods: [PaymentMethodInfo(name: "轉帳", flags: flags)],
                reconciliationStatuses: ["待對帳"]
            )
            #expect(Set(written.categories) == Set(expected.categories))
            expected.categories = ["衣服"]
            #expect(removed == expected)
            #expect(read == LookupCatalogReadResult(catalog: expected, failedKinds: []))
        }
    }

    /// 驗證改名與付款方式的編輯會改寫訂單，沒有改變時回報沒有寫入
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func renameItem_使用中的主檔_訂單一起改寫() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let service = SharedLookupTestAccess(environment: environment).service
            let orders = SharedOrderTestAccess(
                environment: environment,
                makeUUID: { UUID() }
            ).service
            let flags = PaymentMethodFlags(isCardless: true, isBankTransfer: false)
            _ = try await service.addItem(.category, addition("衣服"))
            _ = try await service.addItem(.paymentMethod, addition("轉帳"))
            try await orders.upsertOrder(
                OrderServiceTestSupport.makeOrder(
                    id: "A1",
                    categories: ["衣服"],
                    paymentMethod: "轉帳"
                )
            )

            // When
            let renamed = try await service.renameItem(
                .category,
                LookupItemRename(oldName: "衣服", newName: "服飾")
            )
            let unchanged = try await service.renameItem(
                .category,
                LookupItemRename(oldName: "服飾", newName: " ")
            )
            let edit = try await service.applyPaymentMethodEdit("轉帳", "匯款", flags)
            let orderCount = try await service.countOrders("匯款")
            let previousOrderCount = try await service.countOrders("轉帳")
            let savedOrder = try #require(try await orders.fetchOrders().first)

            // Then
            #expect(renamed?.categories == ["服飾"])
            #expect(unchanged == nil)
            #expect(edit?.catalog.paymentMethods == [PaymentMethodInfo(name: "匯款", flags: flags)])
            #expect(edit?.affectedOrders == [savedOrder])
            #expect(savedOrder.categories == ["服飾"])
            #expect(savedOrder.paymentMethod == "匯款")
            #expect(orderCount == 1)
            #expect(previousOrderCount == 0)
        }
    }

    /// 驗證費用項目的每個欄位都讀得回來，被拒絕時回報原因
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func addFeeItem_新增編輯與刪除_讀回相同的內容() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let service = SharedLookupTestAccess(environment: environment).service
            let rateItem = FeeItemInfo(
                name: "手續費",
                calculation: .rate,
                rateBase: .foreignCardPayment,
                rounding: .roundUp,
                defaultValue: Decimal.literal("0.0275"),
                appliesToNewOrders: true
            )
            let fixedItem = FeeItemInfo(
                name: "包材",
                calculation: .fixedAmount,
                rateBase: .chargedAmount,
                rounding: .unrounded,
                defaultValue: Decimal.literal("12.5"),
                appliesToNewOrders: false
            )

            // When
            let added = try await service.addFeeItem(rateItem)
            let duplicate = try await service.addFeeItem(rateItem)
            let edited = try await service.updateFeeItem("手續費", fixedItem, .refuse)
            let missingName = try await service.updateFeeItem(
                "包材",
                .fixture(name: " "),
                .mergeKeepingExisting
            )
            let removed = try await service.removeFeeItem("包材")

            // Then
            #expect(added == written(feeItems: [rateItem]))
            #expect(duplicate == .rejected(.nameAlreadyUsed))
            #expect(edited == written(feeItems: [fixedItem]))
            #expect(missingName == .rejected(.invalidValue(.emptyName)))
            #expect(removed == LookupCatalog())
        }
    }

    /// 驗證訂單來源的費用與付款方式組合讀得回來，違反規則時帶回造成違反的名稱
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func updateOrderSource_設定費用與付款方式_讀回相同的內容() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let service = SharedLookupTestAccess(environment: environment).service
            let source = OrderSourceInfo(
                name: "門市",
                fees: [LookupServiceTestSupport.feeValue("稅金", "0.05")],
                acceptedPaymentMethods: [AcceptedPaymentMethod(paymentMethodName: "轉帳", fees: [])]
            )
            let sourceWithUnknownFee = OrderSourceInfo(
                name: "門市",
                fees: [LookupServiceTestSupport.feeValue("運費", "1")],
                acceptedPaymentMethods: []
            )
            _ = try await service.addFeeItem(.fixture(name: "稅金"))
            _ = try await service.addItem(.paymentMethod, addition("轉帳"))
            _ = try await service.addItem(.orderSource, addition("官網"))

            // When
            let updated = try await service.updateOrderSource("官網", source, .refuse)
            let rejected = try await service.updateOrderSource("門市", sourceWithUnknownFee, .merge)
            let catalog = try await service.addAcceptedPaymentMethod("門市", addition("現金"))

            // Then
            var expected = LookupCatalog(
                orderSourceInfos: [source],
                paymentMethods: [.withoutFlags(name: "轉帳")],
                feeItems: [.fixture(name: "稅金")]
            )
            #expect(updated == .written(expected))
            #expect(
                rejected == .rejected(.invalidConfiguration(.unknownFeeItem(feeItemName: "運費")))
            )
            expected.orderSourceInfos = [
                OrderSourceInfo(
                    name: "門市",
                    fees: source.fees,
                    acceptedPaymentMethods: [
                        AcceptedPaymentMethod(paymentMethodName: "轉帳", fees: []),
                        AcceptedPaymentMethod(paymentMethodName: "現金", fees: []),
                    ]
                ),
            ]
            #expect(catalog.orderSourceInfos == expected.orderSourceInfos)
            #expect(Set(catalog.paymentMethods.map(\.name)) == ["轉帳", "現金"])
        }
    }

    /// 驗證兩次呼叫之間主檔在別處改過時，以目前的內容當基底寫入
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func updateFeeItem_呼叫之間已經改過_以目前的內容當基底() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let service = SharedLookupTestAccess(environment: environment).service
            let otherWriter = SharedLookupTestAccess(environment: environment).service
            let edited = FeeItemInfo.fixture(name: "稅金", defaultValue: Decimal.literal("0.09"))
            let flags = PaymentMethodFlags(isCardless: true, isBankTransfer: false)
            _ = try await service.addFeeItem(.fixture(name: "稅金"))
            _ = try await service.addItem(.paymentMethod, addition("轉帳"))
            _ = try await otherWriter.updateFeeItem(
                "稅金",
                .fixture(name: "稅金", defaultValue: Decimal.literal("0.05")),
                .refuse
            )
            _ = try await otherWriter.applyPaymentMethodEdit("轉帳", "轉帳", flags)

            // When
            let outcome = try await service.updateFeeItem("稅金", edited, .refuse)
            let edit = try await service.applyPaymentMethodEdit("轉帳", "匯款", .none)

            // Then
            #expect(outcome == written(feeItems: [edited], paymentMethods: [
                PaymentMethodInfo(name: "轉帳", flags: flags),
            ]))
            #expect(edit?.catalog.paymentMethods == [PaymentMethodInfo(name: "匯款", flags: .none)])
        }
    }

    /// 驗證要修改的主檔不存在時回報寫入失敗，也不新增任何項目
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func service_要修改的項目不存在_回報寫入失敗而且不新增() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let service = SharedLookupTestAccess(environment: environment).service

            // When
            let errors = [
                await #expect(throws: PersistenceError.self) {
                    try await service.renameItem(
                        .category,
                        LookupItemRename(oldName: "衣服", newName: "服飾")
                    )
                },
                await #expect(throws: PersistenceError.self) {
                    try await service.applyPaymentMethodEdit("轉帳", "匯款", .none)
                },
                await #expect(throws: PersistenceError.self) {
                    try await service.updateFeeItem("稅金", .fixture(name: "運費"), .refuse)
                },
                await #expect(throws: PersistenceError.self) {
                    try await service.updateOrderSource("官網", .fixture(name: "門市"), .refuse)
                },
            ]
            let read = await service.fetchCatalog()

            // Then
            #expect(errors.map { $0?.resultCode } == Array(repeating: "missingItem", count: 4))
            #expect(read == LookupCatalogReadResult(catalog: LookupCatalog(), failedKinds: []))
        }
    }

    /// 驗證所在的工作被取消時照樣寫完，並收到寫入後的目錄
    ///
    /// - Throws: 建立或使用共用資料庫失敗時丟出錯誤
    @Test
    func addItem_所在的工作被取消_照樣寫完並交回目錄() async throws {
        try await SharedLedgerTestSupport.withLedger { environment in
            // Given
            let service = SharedLookupTestAccess(environment: environment).service

            // When
            let task = Task {
                withUnsafeCurrentTask { $0?.cancel() }
                return try await service.addItem(.category, addition("零食"))
            }
            let catalog = try await task.value

            // Then
            #expect(catalog.categories == ["零食"])
        }
    }

    /// 驗證資料庫沒有開啟時讀取與寫入都失敗，讀取目錄時每一種主檔都算失敗
    ///
    /// - Throws: 建立或刪除暫存目錄失敗時丟出錯誤
    @Test
    func service_資料庫沒有開啟_回報無法使用() async throws {
        try await SharedLedgerTestSupport.withMirroring { _, environment in
            // Given
            let service = SharedLookupTestAccess(environment: environment).service

            // When
            let read = await service.fetchCatalog()
            let errors = [
                await #expect(throws: PersistenceError.self) {
                    try await service.countOrders("轉帳")
                },
                await #expect(throws: PersistenceError.self) {
                    try await service.addItem(.category, addition("衣服"))
                },
                await #expect(throws: PersistenceError.self) {
                    try await service.addFeeItem(.fixture(name: "稅金"))
                },
                await #expect(throws: PersistenceError.self) {
                    try await service.updateOrderSource("官網", .fixture(name: "門市"), .refuse)
                },
            ]

            // Then
            #expect(
                read == LookupCatalogReadResult(
                    catalog: LookupCatalog(),
                    failedKinds: [
                        .orderSource, .category, .paymentMethod, .reconciliationStatus, .feeItem,
                    ]
                )
            )
            #expect(
                errors.map { $0?.resultCode } == Array(repeating: "databaseUnavailable", count: 4)
            )
        }
    }
}

// MARK: - Private Method

private extension SharedLookupLedgerTests {

    /// 建立沒有付款方式旗標的新增內容
    ///
    /// - Parameter name: 名稱
    /// - Returns: 新增內容
    func addition(_ name: String) -> LookupItemAddition {
        LookupItemAddition(name: name, flags: .none)
    }

    /// 建立沒有改寫訂單的費用項目寫入結果
    ///
    /// - Parameters:
    ///   - feeItems: 目錄的費用項目
    ///   - paymentMethods: 目錄的付款方式
    /// - Returns: 已寫入的結果
    func written(
        feeItems: [FeeItemInfo],
        paymentMethods: [PaymentMethodInfo] = []
    ) -> FeeItemWriteOutcome {
        .written(
            FeeItemWriteResult(
                catalog: LookupCatalog(paymentMethods: paymentMethods, feeItems: feeItems),
                affectedOrders: []
            )
        )
    }
}
