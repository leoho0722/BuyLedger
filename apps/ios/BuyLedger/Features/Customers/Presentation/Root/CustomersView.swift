//
//  CustomersView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/1.
//

import BuyLedgerSharedPresentation
import SwiftUI

/// 客戶名單畫面
struct CustomersView: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 客戶列頭像尺寸，隨 Dynamic Type 縮放
    @ScaledMetric(relativeTo: .body)
    private var customerAvatarSize: CGFloat = CustomerListRow.avatarSize

    /// 畫面顯示的值
    let viewState: CustomersViewState

    /// 把使用者的操作交給客戶頁的共用 Store
    let send: @MainActor (_ intent: any SharedPresentation.customers.CustomersIntent) -> Void

    // MARK: - Body

    /// 顯示前三名卡片與全部客戶清單
    var body: some View {
        ScrollView {
            content
                .padding(BLSpacing.large)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .blReadableScrollContent(.text)
        .background(.blBackground)
        .accessibilityIdentifier(BLAccessibilityID.Customers.listRoot)
        .navigationTitle(Text("settings.more.label.customers"))
    }
}

// MARK: - Private Views

private extension CustomersView {

    /// 依訂單載入結果顯示進度、失敗原因、空狀態，或前三名與完整清單
    ///
    /// - Note: 狀態來源是 `CustomersViewState.screenState`，這裡只讀一次
    @ViewBuilder
    var content: some View {
        switch viewState.screenState {
        case .loading:
            loadingIndicator

        case .failed(let message):
            loadFailure(message: message)

        case .empty:
            emptyState

        case .customers:
            VStack(alignment: .leading, spacing: BLSpacing.large) {
                topThree(topCustomers: viewState.topCustomers)

                customerList(customers: viewState.customers)
            }
        }
    }

    /// 訂單載入中的進度指示
    var loadingIndicator: some View {
        ProgressView()
            .accessibilityIdentifier(BLAccessibilityID.Customers.listLoading)
            .frame(maxWidth: .infinity)
            .containerRelativeFrame(.vertical)
    }

    /// 顯示訂單載入失敗的原因與重試鍵
    ///
    /// - Parameter message: 持續顯示的失敗訊息
    /// - Returns: 載入失敗 view
    func loadFailure(message: LocalizedStringResource) -> some View {
        BLLoadFailureView(
            message: message,
            onRetry: {
                send(SharedPresentation.customers.CustomersIntent.RetryRequested.shared)
            },
            retryIdentifier: BLAccessibilityID.Customers.listLoadFailureRetryButton
        )
        .accessibilityIdentifier(BLAccessibilityID.Customers.listLoadFailure)
        .containerRelativeFrame(.vertical)
    }

    /// 沒有訂單時的客戶空狀態
    @ViewBuilder
    var emptyState: some View {
        ContentUnavailableView(
            "customers.list.label.customers",
            systemImage: "person.2",
            description: Text("customers.list.message.createOrderSee")
        )
        .frame(maxWidth: .infinity)
        .containerRelativeFrame(.vertical)
        .background(.blBackground)
        .accessibilityIdentifier(BLAccessibilityID.Customers.listEmptyState)
    }

    /// 組出強調區塊，依序列出累計消費排名前幾名的客戶卡片
    ///
    /// - Parameter topCustomers: 已依累計消費排序並標示名次的前幾名客戶
    /// - Returns: 強調卡片區塊
    @ViewBuilder
    func topThree(topCustomers: [TopCustomer]) -> some View {
        VStack(alignment: .leading, spacing: BLSpacing.medium) {
            Text(viewState.topCountLabel)
                .font(BLTypographyStyle.subhead.font.weight(.semibold))
                .foregroundStyle(.blSecondaryLabel)
                .textCase(.uppercase)

            LazyVGrid(
                columns: [
                    GridItem(.adaptive(minimum: 240, maximum: 360), spacing: BLSpacing.medium),
                ],
                spacing: BLSpacing.medium
            ) {
                ForEach(topCustomers) { ranked in
                    Button {
                        send(
                            SharedPresentation.customers.CustomersIntent.CustomerTapped(
                                name: ranked.customer.name
                            )
                        )
                    } label: {
                        CustomerTopCard(customer: ranked.customer, rank: ranked.rank)
                            .contentShape(
                                RoundedRectangle(cornerRadius: BLRadius.large, style: .continuous)
                            )
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint(
                        Text(
                            LocalizedStringResource(
                                "customers.list.accessibility.viewOrders",
                                defaultValue: "\(ranked.customer.name)"
                            )
                        )
                    )
                    .accessibilityIdentifier(
                        BLAccessibilityID.Customers.topCard(customerName: ranked.customer.id)
                    )
                    // 累計消費放在 `accessibilityValue`，UI 測試從 `element.value` 讀取
                    .accessibilityValue(
                        OptionalPlaceholderFormatStyle(.twd(locale: locale))
                            .format(ranked.customer.totalSpent)
                    )
                }
            }
        }
    }

    /// 顯示全部客戶與各列的訂單摘要
    ///
    /// - Parameter customers: 已聚合的客戶清單
    /// - Returns: 客戶列表
    @ViewBuilder
    func customerList(customers: [CustomerSummary]) -> some View {
        VStack(alignment: .leading, spacing: BLSpacing.medium) {
            HStack(alignment: .firstTextBaseline) {
                Text("customers.list.label.allCustomers")
                    .font(BLTypographyStyle.subhead.font.weight(.semibold))
                    .foregroundStyle(.blSecondaryLabel)
                    .textCase(.uppercase)

                Spacer()

                Text(
                    LocalizedStringResource(
                        "customers.list.label.customerCount",
                        defaultValue: "\(customers.count)"
                    )
                )
                .blTextStyle(.footnote)
                .foregroundStyle(.blSecondaryLabel)
            }

            BLCard(padding: 0) {
                LazyVStack(spacing: 0) {
                    ForEach(Array(customers.enumerated()), id: \.element.id) { index, customer in
                        Button {
                            send(
                                SharedPresentation.customers.CustomersIntent.CustomerTapped(
                                    name: customer.name
                                )
                            )
                        } label: {
                            CustomerListRow(customer: customer)
                                .contentShape(.rect)
                        }
                        .buttonStyle(.plain)
                        .accessibilityHint(
                            Text(
                                LocalizedStringResource(
                                    "customers.list.accessibility.viewOrders",
                                    defaultValue: "\(customer.name)"
                                )
                            )
                        )
                        .accessibilityIdentifier(
                            BLAccessibilityID.Customers.row(customerName: customer.id)
                        )
                        // 累計消費放在 `accessibilityValue`，UI 測試從 `element.value` 讀取
                        .accessibilityValue(
                            OptionalPlaceholderFormatStyle(.twd(locale: locale))
                                .format(customer.totalSpent)
                        )

                        if index < customers.count - 1 {
                            Divider()
                                .padding(
                                    .leading,
                                    CustomerListRow.dividerInset(avatarSize: customerAvatarSize)
                                )
                        }
                    }
                }
            }
        }
    }
}

// MARK: - Preview

#if DEBUG

#Preview("settings.more.label.customers") {
    NavigationStack {
        CustomersView(viewState: .sample, send: { _ in })
    }
}

#endif

#Preview("客戶名單空狀態") {
    NavigationStack {
        CustomersView(viewState: CustomersViewState(content: .loaded([])), send: { _ in })
    }
}

#Preview("客戶名單載入中") {
    NavigationStack {
        CustomersView(viewState: CustomersViewState(content: .loading), send: { _ in })
    }
}

#Preview("客戶名單載入失敗") {
    NavigationStack {
        CustomersView(viewState: CustomersViewState(content: .failed), send: { _ in })
    }
}
