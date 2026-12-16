//
//  OrderEditFeesSection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/8.
//

import ComposableArchitecture
import SwiftUI

/// 訂單來源與付款方式帶入的費用區段，沒有這類費用時整個區段不顯示
struct OrderEditFeesSection: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 畫面的狀態與事件來源，由父層建立後傳入
    @Bindable var store: StoreOf<OrderEditFeature>

    /// 表單共用的鍵盤焦點綁定
    let focusedField: FocusState<OrderEditFeature.State.Field?>.Binding

    // MARK: - Body

    /// 組合區段或元件的內容
    var body: some View {
        if !store.feeSectionEntries.isEmpty {
            Section {
                feeRows
            } header: {
                sectionHeader
            } footer: {
                sectionFooter
            }
        }
    }
}

// MARK: - Private Views

private extension OrderEditFeesSection {

    /// 訂單來源與付款方式帶入的費用，每筆可改數值、向左滑動刪除
    var feeRows: some View {
        ForEach(store.feeSectionEntries, id: \.name) {
            OrderEditFeeRow(store: store, entry: $0, focusedField: focusedField)
        }
    }

    /// 手續費區段標題
    var sectionHeader: some View {
        Text("orders.edit.label.feesSection")
    }

    /// 百分比輸入方式與有效範圍說明，區段內沒有比例費用時不顯示
    @ViewBuilder
    var sectionFooter: some View {
        if store.shouldShowFeeSectionRateNotice {
            Text(store.state.feeRateInputMessage(locale: locale))
                .blTextStyle(.footnote)
                .foregroundStyle(.blSecondaryLabel)
        }
    }
}

// MARK: - Preview

#Preview {
    @Previewable @FocusState var focusedField: OrderEditFeature.State.Field?

    if let id = UUID(uuidString: "00000000-0000-0000-0000-000000000000") {
        Form {
            OrderEditFeesSection(
                store: Store(
                    initialState: OrderEditFeature.State(
                        original: LedgerOrder.sampleOrders[2],
                        id: id,
                        currentDate: Date(timeIntervalSince1970: 0)
                    )
                ) {
                    OrderEditFeature()
                },
                focusedField: $focusedField
            )
        }
    }
}
