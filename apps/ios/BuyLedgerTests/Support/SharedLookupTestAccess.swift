//
//  SharedLookupTestAccess.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/24.
//

import BuyLedgerShared
import BuyLedgerSharedDebugSupport

@testable import BuyLedger

/// 測試準備與讀回共用資料庫的主檔
struct SharedLookupTestAccess: Sendable {

    // MARK: - Properties

    /// 讀回內容的方式
    private let reader: SharedContentTestReader

    /// 寫入內容的方式
    private let writer: SharedContentTestWriter

    // MARK: - Init

    /// 以共用模組的物件建立
    ///
    /// - Parameter environment: 共用模組的物件，資料庫要已經開啟
    init(environment: KotlinReference<SharedEnvironment>) {
        reader = SharedContentTestReader(environment: environment)
        writer = SharedContentTestWriter(environment: environment)
    }
}

// MARK: - Internal Method

extension SharedLookupTestAccess {

    /// 讀取全部主檔
    ///
    /// - Returns: 主檔，各清單依畫面顯示的順序
    /// - Throws: 有任何一種讀取失敗或有讀不懂的值時丟出錯誤
    func fetchCatalog() async throws -> LookupCatalog {
        let content = try await reader.read()
        let decoder = SharedContentTestDecoder()
        return LookupCatalog(
            orderSourceInfos: try content.object.orderSources.map { try decoder.decode($0) },
            categories: content.object.categories,
            paymentMethods: content.object.paymentMethods.map { decoder.decode($0) },
            reconciliationStatuses: content.object.reconciliationStatuses,
            feeItems: try content.object.feeItems.map { try decoder.decode($0) }
        )
    }

    /// 放進一個商品類別
    ///
    /// - Parameter name: 名稱
    /// - Throws: 內容沒有寫入時丟出錯誤
    func putCategory(_ name: String) async throws {
        try await writer.write { writer in
            try await writer.object.putCategory(name: name)
        }
    }

    /// 刪除一個商品類別，訂單保留原本的名稱
    ///
    /// - Parameter name: 名稱；不存在時不改變內容
    /// - Throws: 內容沒有寫入時丟出錯誤
    func removeCategory(_ name: String) async throws {
        try await writer.write { writer in
            try await writer.object.removeCategory(name: name)
        }
    }

    /// 放進一個對帳狀態
    ///
    /// - Parameter name: 名稱
    /// - Throws: 內容沒有寫入時丟出錯誤
    func putReconciliationStatus(_ name: String) async throws {
        try await writer.write { writer in
            try await writer.object.putReconciliationStatus(name: name)
        }
    }

    /// 放進一個付款方式，名稱已存在時只改分類
    ///
    /// - Parameter method: 付款方式與分類
    /// - Throws: 內容沒有寫入時丟出錯誤
    func putPaymentMethod(_ method: PaymentMethodInfo) async throws {
        try await writer.write { writer in
            try await writer.object.putPaymentMethod(paymentMethod: SharedContentTestConverter().convert(method))
        }
    }

    /// 放進一個費用項目，名稱已存在時取代它的設定
    ///
    /// - Parameter item: 費用項目
    /// - Throws: 內容被規則擋下或沒有寫入時丟出錯誤
    func putFeeItem(_ item: FeeItemInfo) async throws {
        try await writer.write { writer in
            try await writer.object.putFeeItem(
                feeItem: SharedContentTestConverter().convert(item)
            )
        }
    }

    /// 放進一個訂單來源，名稱已存在時取代它的設定
    ///
    /// - Parameter source: 訂單來源；引用的費用項目與付款方式要先放進主檔
    /// - Throws: 內容被規則擋下或沒有寫入時丟出錯誤
    func putOrderSource(_ source: OrderSourceInfo) async throws {
        try await writer.write { writer in
            try await writer.object.putOrderSource(
                orderSource: SharedContentTestConverter().convert(source)
            )
        }
    }

    /// 刪除一個訂單來源，訂單保留原本的名稱
    ///
    /// - Parameter name: 名稱；不存在時不改變內容
    /// - Throws: 內容沒有寫入時丟出錯誤
    func removeOrderSource(_ name: String) async throws {
        try await writer.write { writer in
            try await writer.object.removeOrderSource(name: name)
        }
    }

    /// 讓訂單來源接受一個付款方式，兩者不存在時都新增
    ///
    /// - Parameters:
    ///   - method: 付款方式；已存在時保留原本的分類
    ///   - orderSource: 訂單來源的名稱
    /// - Throws: 內容沒有寫入時丟出錯誤
    func acceptPaymentMethod(
        _ method: PaymentMethodInfo,
        for orderSource: String
    ) async throws {
        try await writer.write { writer in
            try await writer.object.acceptPaymentMethod(
                orderSourceName: orderSource,
                paymentMethod: SharedContentTestConverter().convert(method)
            )
        }
    }
}
