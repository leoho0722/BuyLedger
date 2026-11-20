//
//  FeeItemEditFormSheet.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import ComposableArchitecture
import SwiftUI

/// 費用項目的編輯表單 sheet，草稿、焦點、送出被擋下的原因與確認框由子 store 持有
struct FeeItemEditFormSheet: View {

    // MARK: - Properties

    /// App 語系，供比例範圍的百分比文字格式化
    @Environment(\.locale) private var locale

    /// 費用項目表單的 scoped store，草稿與確認框由此讀寫
    @Bindable var store: StoreOf<FeeItemEditFormFeature>

    /// 目前持有鍵盤焦點的欄位，與 `store.focusedField` 同步
    @FocusState private var focusedField: FeeItemEditFormFeature.Field?

    // MARK: - Body

    /// 呈現費用項目表單，取消、捨棄與送出都交給子 store 的 reducer 處理
    var body: some View {
        NavigationStack {
            formContent
        }
        // 有未儲存變更時阻擋下滑關閉，避免草稿靜默遺失；取消鍵改以彈窗確認
        .interactiveDismissDisabled(store.isDirty)
        .alert($store.scope(state: \.$destination, action: \.destination).alert)
    }
}

// MARK: - Private Views

private extension FeeItemEditFormSheet {

    /// 表單內容：名稱、算法、基準、尾數處理、預設值、新訂單自動帶入，以及送出被擋下的原因
    @ViewBuilder
    var formContent: some View {
        Form {
            Section {
                BLTextField(
                    LookupCatalogKind.feeItem.nameFieldPlaceholder,
                    text: $store.draftName,
                    focus: $focusedField,
                    equals: .name
                )
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .accessibilityIdentifier(BLAccessibilityID.FeeItemEdit.nameField)
            }

            Section {
                Picker(selection: $store.draftCalculation) {
                    ForEach(FeeCalculation.allCases, id: \.self) {
                        Text($0.title)
                    }
                } label: {
                    Text("orders.lookup.label.feeItemCalculation")
                }
                .accessibilityIdentifier(BLAccessibilityID.FeeItemEdit.calculationPicker)

                // 基準只對比例有意義，固定金額隱藏此欄
                if store.shouldShowRateBase {
                    Picker(selection: $store.draftRateBase) {
                        ForEach(FeeRateBase.allCases, id: \.self) {
                            Text($0.title)
                        }
                    } label: {
                        Text("orders.lookup.label.feeItemRateBase")
                    }
                    .accessibilityIdentifier(BLAccessibilityID.FeeItemEdit.rateBasePicker)
                }

                Picker(selection: $store.draftRounding) {
                    ForEach(FeeRounding.allCases, id: \.self) {
                        Text($0.title)
                    }
                } label: {
                    Text("orders.lookup.label.feeItemRounding")
                }
                .accessibilityIdentifier(BLAccessibilityID.FeeItemEdit.roundingPicker)
            }

            Section {
                BLNumberField(
                    "orders.lookup.label.feeItemDefaultValue",
                    value: $store.draftValue,
                    format: .number.precision(.fractionLength(0...2)).grouping(.never),
                    focus: $focusedField,
                    equals: .value
                )
                .keyboardType(.decimalPad)
                .accessibilityIdentifier(BLAccessibilityID.FeeItemEdit.valueField)
            } footer: {
                Text("orders.lookup.message.feeItemValueHint")
                    .blTextStyle(.footnote)
                    .foregroundStyle(.blSecondaryLabel)
            }

            Section {
                Toggle(
                    "orders.lookup.label.feeItemAppliesToNewOrders",
                    isOn: $store.draftAppliesToNewOrders
                )
                .accessibilityIdentifier(BLAccessibilityID.FeeItemEdit.appliesToNewOrdersToggle)
            }

            if let rejection = store.rejection {
                Section {
                    Text(rejection.localizedMessage(locale: locale))
                        .foregroundStyle(.blRed)
                        .accessibilityIdentifier(BLAccessibilityID.FeeItemEdit.problemMessage)
                }
            }
        }
        .blReadableScrollContent(.form)
        .formStyle(.grouped)
        .scrollDismissesKeyboard(.interactively)
        .bind($store.focusedField, to: $focusedField)
        .accessibilityIdentifier(BLAccessibilityID.FeeItemEdit.root)
        .navigationTitle(Text(store.title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                Button("common.action.cancel") {
                    store.send(.view(.cancelButtonTapped))
                }
                .accessibilityIdentifier(BLAccessibilityID.FeeItemEdit.cancelButton)
            }

            ToolbarItem(placement: .confirmationAction) {
                Button {
                    store.send(.view(.saveButtonTapped))
                } label: {
                    Image(systemName: "checkmark")
                }
                .buttonStyle(.borderedProminent)
                .accessibilityLabel(Text(store.submitTitle))
                .accessibilityIdentifier(BLAccessibilityID.FeeItemEdit.saveButton)
            }

            // 只有預設值欄位使用數字鍵盤，聚焦時才顯示完成鍵
            if store.focusedField == .value {
                ToolbarItemGroup(placement: .keyboard) {
                    Spacer()

                    Button {
                        store.focusedField = nil
                    } label: {
                        Image(systemName: "checkmark")
                    }
                    .accessibilityLabel(Text("common.action.button.done"))
                    .accessibilityIdentifier(BLAccessibilityID.Common.keyboardDoneButton)
                }
            }
        }
    }
}

// MARK: - Preview

#Preview("新增費用項目") {
    FeeItemEditFormSheet(
        store: Store(
            initialState: FeeItemEditFormFeature.State(original: nil, catalog: LookupCatalog())
        ) {
            FeeItemEditFormFeature()
        }
    )
}
