//
//  OrdersRegularDetailColumn.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/5.
//

import LeoKit
import SwiftUI

/// 分欄的訂單詳情欄；窄版時由系統推入同一個畫面
struct OrdersRegularDetailColumn: View {

    // MARK: - Properties

    /// 決定目前詳情的 Coordinator
    @Environment(OrdersCoordinator.self) private var coordinator

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    // MARK: - Body

    /// 有開啟的詳情時顯示它，否則顯示選擇提示
    var body: some View {
        if let route = coordinator.path.last {
            coordinator.destination(for: route)
        } else {
            emptyState
        }
    }
}

// MARK: - Private Views

private extension OrdersRegularDetailColumn {

    /// 沒有開啟詳情時的選擇提示
    var emptyState: some View {
        LKEmptyState(
            AppLanguage.resolve("orders.edit.label.selectOrders", locale: locale),
            systemImage: "list.bullet.rectangle"
        )
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(LKColor.bgCanvas)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(BLAccessibilityID.Orders.detailEmptyState)
    }
}

// MARK: - Preview

#if DEBUG

#Preview("訂單詳情欄") {
    @Previewable @State var coordinator = OrdersCoordinator(
        factories: .previewValue,
        photoService: .previewValue,
        photoLoader: .fixed(photosByHash: [:]),
        navigate: { _ in }
    )

    NavigationStack {
        OrdersRegularDetailColumn()
    }
    .environment(coordinator)
    .onAppear {
        coordinator.open()
        coordinator.showDetail(of: "BL-SAMPLE")
    }
}

#endif
