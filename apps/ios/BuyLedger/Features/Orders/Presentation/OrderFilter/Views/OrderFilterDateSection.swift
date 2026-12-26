//
//  OrderFilterDateSection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/9.
//

import SwiftUI

/// 篩選表單的日期選單列，只更新暫存日期
struct OrderFilterDateSection: View {

    // MARK: - Properties

    /// 暫存的日期區間
    @Binding var datePeriod: OrderDatePeriod

    // MARK: - Body

    /// 日期選單與目前暫存值
    var body: some View {
        Menu {
            datePicker
        } label: {
            menuLabel
        }
        .buttonStyle(.plain)
        .menuOrder(.fixed)
        .accessibilityIdentifier(BLAccessibilityID.Orders.filterDateMenuButton)
    }
}

// MARK: - Private Views

private extension OrderFilterDateSection {

    /// 以原生單選語意標記目前暫存日期
    var datePicker: some View {
        Picker(selection: $datePeriod) {
            ForEach(OrderDatePeriod.orderBrowsingCases) {
                Text($0.title)
                    .tag($0)
                    .accessibilityIdentifier(BLAccessibilityID.Orders.filterDatePeriod($0.id))
                    .accessibilityAddTraits(datePeriod == $0 ? .isSelected : [])
            }
        } label: {
            Text("orders.list.label.dateRange")
        }
        .pickerStyle(.inline)
        .labelsHidden()
    }

    /// 日期標題與目前的暫存值
    var menuLabel: some View {
        OrderFilterMenuLabel(systemImage: "calendar", title: "orders.list.label.dateRange") {
            Text(datePeriod.title)
        }
    }
}

// MARK: - Preview

#Preview("日期區間選單") {
    List {
        OrderFilterDateSection(datePeriod: .constant(.thisMonth))
    }
}
