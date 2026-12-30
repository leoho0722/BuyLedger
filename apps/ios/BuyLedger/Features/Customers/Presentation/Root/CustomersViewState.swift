//
//  CustomersViewState.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Foundation

/// 客戶頁顯示的值，由共用模組的客戶頁狀態對映
struct CustomersViewState: SharedViewState, Sendable {

    // MARK: - Properties

    /// 訂單讀取的結果與讀到的客戶列
    let content: Content
}

// MARK: - Init

extension CustomersViewState {

    /// 由共用模組的客戶頁狀態建立
    ///
    /// - Parameters:
    ///   - state: 共用模組的客戶頁狀態
    ///   - reader: 讀取以字串交出的數值
    @MainActor
    init(_ state: SharedPresentation.customers.CustomersState, reader: SharedFieldReader) {
        switch state.content.sealedType() {
        case .loading:
            content = .loading

        case .failed:
            content = .failed

        case .loaded(let loaded):
            content = .loaded(
                loaded.value.customers.map { CustomerSummary($0, reader: reader) },
                topCustomerLimit: Int(loaded.value.topCustomerLimit)
            )
        }
    }
}

// MARK: - Computed Properties

extension CustomersViewState {

    /// 客戶頁沒有 sheet 與 alert
    var isPresentingModal: Bool {
        false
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
        /// - Parameters:
        ///   - customers: 依累計消費由高到低的客戶列
        ///   - topCustomerLimit: 強調區塊的名額，由共用模組決定
        case loaded([CustomerSummary], topCustomerLimit: Int)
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
        guard case .loaded(let customers, _) = content else {
            return []
        }
        return customers
    }

    /// 強調區塊的名額，沒有讀到時是 0，這時不顯示強調區塊
    var topCustomerLimit: Int {
        guard case .loaded(_, let topCustomerLimit) = content else {
            return 0
        }
        return topCustomerLimit
    }

    /// 強調區塊的前幾名客戶，沿用客戶列的順序標示名次 (由 1 起算)
    var topCustomers: [TopCustomer] {
        customers
            .prefix(topCustomerLimit)
            .enumerated()
            .map { TopCustomer(rank: $0.offset + 1, customer: $0.element) }
    }

    /// 強調區塊標題，名額固定，客戶比較少時也不變
    var topCountLabel: LocalizedStringResource {
        LocalizedStringResource(
            "customers.list.label.topCount",
            defaultValue: "\(topCustomerLimit)"
        )
    }

    /// 依讀取結果決定顯示進度、失敗原因、空名單或客戶清單
    var screenState: ScreenState {
        switch content {
        case .loading:
            return .loading

        case .failed:
            return .failed("orders.general.message.ordersLoadFailed")

        case .loaded(let customers, _):
            return customers.isEmpty ? .empty : .customers
        }
    }

    #if DEBUG

    /// Preview 使用的固定客戶清單
    static var sample: CustomersViewState {
        CustomersViewState(
            content: .loaded(
                [
                    CustomerSummary(
                        name: "陳小美",
                        tier: .vip,
                        orderCount: 12,
                        totalSpent: 48_600,
                        lastOrderDate: Date(timeIntervalSince1970: 1_777_000_000)
                    ),
                    CustomerSummary(
                        name: "林大同",
                        tier: .regular,
                        orderCount: 3,
                        totalSpent: 5_200,
                        lastOrderDate: Date(timeIntervalSince1970: 1_776_000_000)
                    ),
                ],
                topCustomerLimit: 3
            )
        )
    }

    #endif
}
