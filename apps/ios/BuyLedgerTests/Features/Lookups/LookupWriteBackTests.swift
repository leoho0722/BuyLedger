//
//  LookupWriteBackTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerShared
import BuyLedgerSharedData
import Foundation
import Testing

@testable import BuyLedger

/// `LookupWriteBack` 的單元測試，操作由真的共用資料庫交出
struct LookupWriteBackTests {

    /// 驗證每一種寫入在 SwiftData 重做之後，目錄與被改寫的訂單都和共用資料庫相同
    ///
    /// - Parameter write: 要執行的寫入
    /// - Throws: 建立或使用資料庫失敗時丟出錯誤
    @Test(arguments: Write.allCases)
    func replay_每一種寫入_SwiftData和共用資料庫相同(write: Write) async throws {
        try await SharedLedgerTestSupport.withWriteBackRecorder { environment, recorder in
            // Given
            let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
            let shared = SharedLookupTestAccess(environment: environment).service
            let sharedOrders = SharedOrderTestAccess(environment: environment, makeUUID: { UUID() })
                .service
            try await prepareCatalog(with: shared)
            try await sharedOrders.createOrder(
                OrderServiceTestSupport.makeOrder(
                    id: "A1",
                    categories: ["衣服"],
                    paymentMethod: "轉帳"
                )
            )
            let preparedCount = recorder.operations.count

            // When
            try await write.perform(with: shared)
            let writeBack = LedgerWriteBack(database: database)
            var outcomes: [MirroredWriteOutcome] = []
            for operation in recorder.operations {
                outcomes.append(await writeBack.replay(operation.object))
            }

            // Then
            #expect(try lastWrite(of: recorder) == write)
            #expect(outcomes == Array(repeating: .same, count: preparedCount + 1))
            let catalog = await shared.fetchCatalog()
            let orders = try await sharedOrders.fetchOrders()
            #expect(catalog.failedKinds == [])
            #expect(await LookupService.swiftData(database: database).fetchCatalog() == catalog)
            #expect(try await OrderService.swiftData(database: database).fetchOrders() == orders)
        }
    }

    /// 驗證共用資料庫已經寫入，SwiftData 卻拒絕或認為沒有改變時記為不同
    ///
    /// - Parameter rejection: 在空的 SwiftData 重做的寫入與預期的代碼
    /// - Throws: 使用資料庫失敗時丟出錯誤
    @Test(arguments: Rejection.allCases)
    func replay_SwiftData沒有寫入_記為不同(rejection: Rejection) async throws {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        _ = try await LookupService.swiftData(database: database).addFeeItem(.fixture(name: "稅金"))

        // When
        let outcome = await LookupWriteBack(database: database).replay(rejection.operation)

        // Then
        let difference = ReturnedContentDifference(
            legacyCode: rejection.legacyCode,
            sharedCode: "succeeded",
            fieldNames: []
        )
        #expect(outcome == .different(difference))
    }

    /// 驗證有讀不懂的值時不重做，SwiftData 不變
    @Test
    func replay_預設值讀不懂_結果不明而且SwiftData不變() async {
        // Given
        let database = BuyLedgerDatabaseTestSupport.makeInMemoryDatabase()
        let operation = SharedData.LookupWriteBackOperation.AddFeeItem(
            feeItem: SharedData.RawFeeItem(
                name: "稅金",
                calculation: "fixedAmount",
                rateBase: "chargedAmount",
                rounding: "unrounded",
                defaultValue: "abc",
                appliesToNewOrders: false
            )
        )

        // When
        let outcome = await LookupWriteBack(database: database).replay(operation)
        let catalog = await LookupService.swiftData(database: database).fetchCatalog()

        // Then
        #expect(outcome == .unknown)
        #expect(catalog == LookupCatalogReadResult(catalog: LookupCatalog(), failedKinds: []))
    }
}

// MARK: - Nested Types

extension LookupWriteBackTests {

    /// 每一種寫回操作各一個
    enum Write: CaseIterable, Sendable {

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

    /// SwiftData 不會寫入的狀況
    enum Rejection: CaseIterable, Sendable {

        /// 費用項目的名稱已經被使用
        case duplicateFeeItem

        /// 新名稱是空白
        case blankRename

        /// 付款方式的新名稱是空白
        case blankPaymentMethodName
    }
}

private extension LookupWriteBackTests.Write {

    /// 對應的寫回操作；新增操作時編譯會失敗，要同時加上測試
    ///
    /// - Parameter operation: 共用資料庫交出的操作
    init(_ operation: SharedData.LookupWriteBackOperation_SealedType) {
        switch operation {
        case .addItem:
            self = .addItem

        case .removeItem:
            self = .removeItem

        case .renameItem:
            self = .renameItem

        case .applyPaymentMethodEdit:
            self = .applyPaymentMethodEdit

        case .addFeeItem:
            self = .addFeeItem

        case .removeFeeItem:
            self = .removeFeeItem

        case .updateFeeItem:
            self = .updateFeeItem

        case .updateOrderSource:
            self = .updateOrderSource

        case .addAcceptedPaymentMethod:
            self = .addAcceptedPaymentMethod
        }
    }

    /// 執行這個寫入，目錄的內容見 `prepareCatalog(with:)`
    ///
    /// - Parameter service: 要呼叫的主檔 Service
    /// - Throws: Service 丟出的錯誤
    func perform(with service: LookupService) async throws {
        let cardless = PaymentMethodFlags(isCardless: true, isBankTransfer: false)
        switch self {
        case .addItem:
            _ = try await service.addItem(
                .paymentMethod,
                LookupItemAddition(name: "無卡", flags: cardless)
            )

        case .removeItem:
            _ = try await service.removeItem(.category, "鞋子")

        case .renameItem:
            _ = try await service.renameItem(
                .category,
                LookupItemRename(oldName: "衣服", newName: "服飾")
            )

        case .applyPaymentMethodEdit:
            _ = try await service.applyPaymentMethodEdit("轉帳", "匯款", cardless)

        case .addFeeItem:
            _ = try await service.addFeeItem(
                FeeItemInfo(
                    name: "手續費",
                    calculation: .rate,
                    rateBase: .foreignCardPayment,
                    rounding: .roundUp,
                    defaultValue: Decimal.literal("0.0275"),
                    appliesToNewOrders: true
                )
            )

        case .removeFeeItem:
            _ = try await service.removeFeeItem("運費")

        case .updateFeeItem:
            _ = try await service.updateFeeItem("稅金", .fixture(name: "運費"), .mergeUsingEdited)

        case .updateOrderSource:
            let edited = OrderSourceInfo(
                name: "門市",
                fees: [LookupServiceTestSupport.feeValue("稅金", "0.05")],
                acceptedPaymentMethods: [
                    AcceptedPaymentMethod(
                        paymentMethodName: "轉帳",
                        fees: [LookupServiceTestSupport.feeValue("運費", "0.06")]
                    ),
                ]
            )
            _ = try await service.updateOrderSource("官網", edited, .refuse)

        case .addAcceptedPaymentMethod:
            _ = try await service.addAcceptedPaymentMethod(
                "官網",
                LookupItemAddition(name: "無卡", flags: cardless)
            )
        }
    }
}

private extension LookupWriteBackTests.Rejection {

    /// 要重做的寫入
    var operation: any SharedData.LookupWriteBackOperation {
        switch self {
        case .duplicateFeeItem:
            return SharedData.LookupWriteBackOperation.AddFeeItem(
                feeItem: SharedData.RawFeeItem(
                    name: "稅金",
                    calculation: "fixedAmount",
                    rateBase: "chargedAmount",
                    rounding: "unrounded",
                    defaultValue: "0",
                    appliesToNewOrders: false
                )
            )

        case .blankRename:
            return SharedData.LookupWriteBackOperation.RenameItem(
                kind: .CATEGORY,
                oldName: "衣服",
                newName: " "
            )

        case .blankPaymentMethodName:
            return SharedData.LookupWriteBackOperation.ApplyPaymentMethodEdit(
                originalName: "轉帳",
                newName: " ",
                isCardless: false,
                isBankTransfer: false
            )
        }
    }

    /// 預期記下的 SwiftData 結果代碼
    var legacyCode: String {
        switch self {
        case .duplicateFeeItem:
            return "rejected.nameAlreadyUsed"

        case .blankRename, .blankPaymentMethodName:
            return "unchanged"
        }
    }
}

// MARK: - Private Method

private extension LookupWriteBackTests {

    /// 建立每一種主檔，讓每一種寫入都有對象
    ///
    /// - Parameter service: 寫入共用資料庫的主檔 Service
    /// - Throws: Service 丟出的錯誤
    func prepareCatalog(with service: LookupService) async throws {
        for name in ["衣服", "鞋子"] {
            _ = try await service.addItem(.category, LookupItemAddition(name: name, flags: .none))
        }
        _ = try await service.addItem(
            .orderSource,
            LookupItemAddition(name: "官網", flags: .none)
        )
        _ = try await service.addItem(
            .reconciliationStatus,
            LookupItemAddition(name: "待對帳", flags: .none)
        )
        _ = try await service.addItem(
            .paymentMethod,
            LookupItemAddition(
                name: "轉帳",
                flags: PaymentMethodFlags(isCardless: false, isBankTransfer: true)
            )
        )
        for name in ["稅金", "運費"] {
            _ = try await service.addFeeItem(.fixture(name: name))
        }
    }

    /// 最後一筆寫入的種類
    ///
    /// - Parameter recorder: 記下寫入的掛勾
    /// - Returns: 寫入的種類，不是主檔的寫入時為 `nil`
    /// - Throws: 還沒有寫入時丟出錯誤
    func lastWrite(of recorder: WriteBackRecorder) throws -> Write? {
        let operation = try #require(recorder.operations.last)
        guard case .lookupWriteBackOperation(let lookupOperation) =
            operation.object.sealedType() else {
            return nil
        }
        return Write(lookupOperation)
    }
}
