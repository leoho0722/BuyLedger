//
//  LookupKind.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/23.
//

/// 訂單引用與改名所對映的四種主檔種類
enum LookupKind: String, CaseIterable, Sendable {

    /// 訂單使用的來源主檔
    case orderSource

    /// 訂單使用的商品分類主檔
    case category

    /// 訂單使用的付款方式主檔
    case paymentMethod

    /// 訂單使用的對帳狀態主檔
    case reconciliationStatus
}

// MARK: - Internal Method

extension LookupKind {

    /// 訂單是否引用此主檔種類的指定值
    ///
    /// - Parameters:
    ///   - order: 要檢查的訂單
    ///   - name: 要比對的主檔值
    /// - Returns: 該訂單是否引用此值
    func isReferenced(by order: LedgerOrder, name: String) -> Bool {
        switch self {
        case .orderSource:
            order.orderSource == name

        case .category:
            order.categories.contains(name)

        case .paymentMethod:
            order.paymentMethod == name

        case .reconciliationStatus:
            order.reconciliationStatus == name
        }
    }

    /// 依此主檔種類的規則重建訂單
    ///
    /// - Parameters:
    ///   - order: 要重建的訂單
    ///   - oldName: 舊名稱
    ///   - newName: 新名稱
    /// - Returns: 套用更名後的訂單
    func renamingReference(
        in order: LedgerOrder,
        from oldName: String,
        to newName: String
    ) -> LedgerOrder {
        switch self {
        case .orderSource:
            order.renamingOrderSource(to: newName)

        case .category:
            order.renamingCategory(from: oldName, to: newName)

        case .paymentMethod:
            order.renamingPaymentMethod(to: newName)

        case .reconciliationStatus:
            order.renamingReconciliationStatus(to: newName)
        }
    }
}
