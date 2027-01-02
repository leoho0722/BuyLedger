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

    /// 設定頁
    case settings

    /// 開團清單
    case campaignList

    /// 一筆訂單的詳情
    ///
    /// - Parameter orderID: 訂單編號
    case orderDetail(orderID: String)

    /// 新增、編輯訂單或確認合併的表單
    ///
    /// - Parameter seed: 開啟表單的方式
    case orderForm(OrderFormSeed)

    /// 選擇要和一筆訂單合併的另一筆
    ///
    /// - Parameter primaryID: 主訂單編號
    case orderMerge(primaryID: String)

    /// 訂單清單，保留原本的篩選條件
    case orderList

    /// 指定商品類別的訂單
    ///
    /// - Parameter categoryName: 商品類別名稱
    case ordersOfCategory(categoryName: String)

    /// 一個開團的詳情
    ///
    /// - Parameter campaignID: 開團識別值
    case campaignDetail(campaignID: String)

    /// 開團的新增或編輯表單
    ///
    /// - Parameter campaignID: 要編輯的開團識別值；新增時為 `nil`
    case campaignForm(campaignID: String?)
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

        case .settings:
            self = .settings

        case .campaignList:
            self = .campaignList

        case .orderDetail(let orderDetail):
            self = .orderDetail(orderID: orderDetail.value.orderId)

        case .orderForm(let orderForm):
            self = .orderForm(OrderFormSeed(orderForm.value.seed))

        case .orderMerge(let orderMerge):
            self = .orderMerge(primaryID: orderMerge.value.primaryId)

        case .orderList:
            self = .orderList

        case .ordersOfCategory(let ordersOfCategory):
            self = .ordersOfCategory(categoryName: ordersOfCategory.value.categoryName)

        case .campaignDetail(let campaignDetail):
            self = .campaignDetail(campaignID: campaignDetail.value.campaignId)

        case .campaignForm(let campaignForm):
            self = .campaignForm(campaignID: campaignForm.value.campaignId)
        }
    }
}
