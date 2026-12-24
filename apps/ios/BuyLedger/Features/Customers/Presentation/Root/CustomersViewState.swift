//
//  CustomersViewState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation
import OSLog

/// 客戶頁顯示的值，由共用模組的客戶頁狀態對映
struct CustomersViewState: Equatable, Sendable {

    // MARK: - Properties

    /// 強調區塊顯示的前幾名客戶數量
    private static let topHighlightCount = 3

    /// 訂單讀取的結果與讀到的客戶列
    let content: Content
}

// MARK: - Init

extension CustomersViewState {

    /// 由共用模組的客戶頁狀態建立
    ///
    /// - Parameters:
    ///   - state: 共用模組的客戶頁狀態
    ///   - recordFault: 金額讀不懂時寫下紀錄，預設寫進 `AppLogger.sharedStore`
    init(
        _ state: SharedPresentation.customers.CustomersState,
        recordFault: (_ message: String) -> Void = {
            AppLogger.sharedStore.fault("\($0, privacy: .public)")
        }
    ) {
        switch state.content.sealedType() {
        case .loading:
            content = .loading

        case .failed:
            content = .failed

        case .loaded(let loaded):
            content = .loaded(
                loaded.value.customers.map {
                    CustomerSummary($0, recordFault: recordFault)
                }
            )
        }
    }
}

// MARK: - Nested Types

extension CustomersViewState {

    /// 訂單讀取的結果
    enum Content: Equatable, Sendable {

        /// 還沒有讀到訂單
        case loading

        /// 第一次讀取就失敗
        case failed

        /// 已讀到客戶列，沒有客戶時是空清單
        ///
        /// - Parameter customers: 依累計消費由高到低的客戶列
        case loaded([CustomerSummary])
    }

    /// 客戶頁依讀取結果顯示的內容種類
    enum ScreenState: Equatable, Sendable {

        /// 訂單尚在載入，顯示進度
        case loading

        /// 訂單載入失敗，顯示原因並提供重試
        ///
        /// - Parameter message: 訂單載入失敗的原因
        case failed(LocalizedStringResource)

        /// 訂單已載入，但沒有客戶資料
        case empty

        /// 訂單已載入，顯示客戶清單
        case customers
    }
}

// MARK: - Computed Properties

extension CustomersViewState {

    /// 依累計消費由高到低排列的客戶列，沒有讀到時是空清單
    var customers: [CustomerSummary] {
        guard case .loaded(let customers) = content else {
            return []
        }
        return customers
    }

    /// 強調區塊的前幾名客戶，沿用客戶列的順序標示名次 (由 1 起算)
    var topCustomers: [TopCustomer] {
        customers
            .prefix(Self.topHighlightCount)
            .enumerated()
            .map { TopCustomer(rank: $0.offset + 1, customer: $0.element) }
    }

    /// 強調區塊標題，顯示固定名額的前三名
    var topCountLabel: LocalizedStringResource {
        LocalizedStringResource(
            "customers.list.label.topCount",
            defaultValue: "\(Self.topHighlightCount)"
        )
    }

    /// 依讀取結果決定顯示進度、失敗原因、空名單或客戶清單
    var screenState: ScreenState {
        switch content {
        case .loading:
            return .loading

        case .failed:
            return .failed("orders.general.message.ordersLoadedTry")

        case .loaded(let customers):
            return customers.isEmpty ? .empty : .customers
        }
    }

    #if DEBUG

    /// Preview 使用的固定客戶清單
    static var sample: CustomersViewState {
        CustomersViewState(
            content: .loaded([
                CustomerSummary(
                    name: "陳小美",
                    initials: "陳",
                    tier: .vip,
                    orderCount: 12,
                    totalSpent: 48_600,
                    lastOrderDate: Date(timeIntervalSince1970: 1_777_000_000)
                ),
                CustomerSummary(
                    name: "林大同",
                    initials: "林",
                    tier: .regular,
                    orderCount: 3,
                    totalSpent: 5_200,
                    lastOrderDate: Date(timeIntervalSince1970: 1_776_000_000)
                ),
            ])
        )
    }

    #endif
}
