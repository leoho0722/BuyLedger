//
//  AppDestination.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation

/// 共用畫面要求前往的目的地，由父層轉成自己的導覽
enum AppDestination: Equatable, Sendable {

    /// 指定客戶的訂單
    ///
    /// - Parameter customerName: 客戶姓名
    case ordersOfCustomer(customerName: String)

    /// 資料遷移狀態頁
    case migrationStatus

    /// 指定開團的詳情
    ///
    /// - Parameter campaignName: 開團名稱
    case campaignNamed(campaignName: String)

    /// 新增訂單的表單
    case newOrder

    /// 全部訂單的清單
    case allOrders

    /// 指定商品類別的訂單
    ///
    /// - Parameter categoryName: 商品類別名稱
    case ordersOfCategory(categoryName: String)
}

// MARK: - Init

extension AppDestination {

    /// 由共用模組的目的地建立
    ///
    /// 列出每個種類、沒有 `default`，共用模組新增目的地時編譯失敗
    ///
    /// - Parameter destination: 共用模組的目的地
    init(_ destination: any SharedPresentation.Destination) {
        switch destination.sealedType() {
        case .ordersOfCustomer(let ordersOfCustomer):
            self = .ordersOfCustomer(customerName: ordersOfCustomer.value.customerName)

        case .migrationStatus:
            self = .migrationStatus

        case .campaignNamed(let campaignNamed):
            self = .campaignNamed(campaignName: campaignNamed.value.campaignName)

        case .newOrder:
            self = .newOrder

        case .allOrders:
            self = .allOrders

        case .ordersOfCategory(let ordersOfCategory):
            self = .ordersOfCategory(categoryName: ordersOfCategory.value.categoryName)
        }
    }
}
