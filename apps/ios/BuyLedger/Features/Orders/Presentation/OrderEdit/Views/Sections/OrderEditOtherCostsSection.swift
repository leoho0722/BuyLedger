//
//  OrderEditOtherCostsSection.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/16.
//

import ComposableArchitecture
import SwiftUI

/// 手動加入或自動帶入的其他成本區段，可從費用項目主檔加入尚未在訂單上的項目
struct OrderEditOtherCostsSection: View {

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
        Section {
            otherCostRows

            addOtherCostButton
        } header: {
            sectionHeader
        } footer: {
            sectionFooter
        }
    }
}

// MARK: - Private Views

private extension OrderEditOtherCostsSection {

    /// 來源為其他的費用，每筆可改數值、向左滑動刪除
    var otherCostRows: some View {
        ForEach(store.otherCostEntries, id: \.name) {
            OrderEditFeeRow(store: store, entry: $0, focusedField: focusedField)
        }
    }

    /// 開啟費用項目選擇器，加入主檔中尚未在訂單上的項目
    var addOtherCostButton: some View {
        Button {
            pickerStore.send(.view(.feeItemPickerTapped))
        } label: {
            Label("orders.lookup.label.addFee", systemImage: "plus.circle.fill")
        }
        .accessibilityIdentifier(BLAccessibilityID.OrderEdit.addOtherCostButton)
    }

    /// 其他成本區段標題
    var sectionHeader: some View {
        Text("orders.edit.label.otherCostsSection")
    }

    /// 百分比輸入方式與有效範圍說明，區段內沒有比例費用時不顯示
    @ViewBuilder
    var sectionFooter: some View {
        if store.shouldShowOtherCostsRateNotice {
            Text(store.state.feeRateInputMessage(locale: locale))
                .blTextStyle(.footnote)
                .foregroundStyle(.blSecondaryLabel)
        }
    }
}

// MARK: - Private Method

private extension OrderEditOtherCostsSection {

    /// 只負責選項清單、選擇器路由與選取請求的子 store
    var pickerStore: StoreOf<OrderEditPickersFeature> {
        store.scope(\.pickers, action: \.pickers)
    }
}

// MARK: - Preview

#Preview {
    @Previewable @FocusState var focusedField: OrderEditFeature.State.Field?

    if let id = UUID(uuidString: "00000000-0000-0000-0000-000000000000") {
        Form {
            OrderEditOtherCostsSection(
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
