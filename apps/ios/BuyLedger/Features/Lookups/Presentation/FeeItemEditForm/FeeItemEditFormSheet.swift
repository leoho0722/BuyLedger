//
//  FeeItemEditFormSheet.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/11/18.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI

/// 費用項目的編輯表單 sheet，輸入、焦點、送出被擋下的原因與確認框由共用 Store 的宿主持有
struct FeeItemEditFormSheet: View {

    // MARK: - Properties

    /// App 語系，供比例範圍的百分比文字格式化
    @Environment(\.locale) private var locale

    /// 輸入欄的鍵盤焦點
    ///
    /// - Note: 實際狀態由宿主的 `focusedField` 持有
    @FocusState private var focusedField: FeeItemManagementViewState.FocusedField?

    /// 費用項目管理共用 Store 的宿主，提供表單的值、焦點與輸入元件的綁定
    let host: FeeItemManagementStoreFactory.Host

    /// 呈現 sheet 時的表單；Store 清掉表單後，關閉動畫期間仍顯示它
    let presentedForm: FeeItemEditForm

    /// 把使用者的操作交給費用項目管理的共用 Store
    let send: @MainActor (
        _ intent: any SharedPresentation.lookups.feeitems.FeeItemManagementIntent
    ) -> Void

    // MARK: - Body

    /// 呈現費用項目表單，取消、捨棄與送出都交給共用 Store 處理
    var body: some View {
        NavigationStack {
            formContent
        }
        // 有未儲存變更時阻擋下滑關閉，避免草稿靜默遺失；取消鍵改以彈窗確認
        .interactiveDismissDisabled(form.isDismissDisabled)
        .alert(
            "orders.list.label.discardChanges",
            isPresented: isDiscardConfirmationPresented
        ) {
            discardButtons
        } message: {
            Text("orders.lookup.message.itemHasUnsaved")
        }
        .alert(
            "orders.lookup.label.feeItemMergeTitle",
            isPresented: isMergeConfirmationPresented
        ) {
            mergeButtons
        } message: {
            Text("orders.lookup.message.feeItemMergeNotice")
        }
    }
}

// MARK: - Private Views

private extension FeeItemEditFormSheet {

    /// 表單內容：名稱、算法、基準、尾數處理、預設值、新訂單自動帶入，以及送出被擋下的原因
    @ViewBuilder
    var formContent: some View {
        Form {
            nameSection

            calculationSection

            valueSection

            Section {
                Toggle(
                    "orders.lookup.label.feeItemAppliesToNewOrders",
                    isOn: appliesToNewOrders
                )
                .accessibilityIdentifier(BLAccessibilityID.FeeItemEdit.appliesToNewOrdersToggle)
            }

            if let rejection = form.rejection {
                Section {
                    Text(rejection.localizedMessage(locale: locale))
                        .foregroundStyle(LKColor.dangerInk)
                        .accessibilityIdentifier(BLAccessibilityID.FeeItemEdit.problemMessage)
                }
            }

            if let problem = form.problem {
                LookupFormProblemSection(
                    problem: problem,
                    saveFailedMessage: form.saveFailedMessage
                ) {
                    send(FeeItemManagementIntent.LatestContentRequested.shared)
                }
            }
        }
        .blReadableScrollContent(.form)
        .formStyle(.grouped)
        .scrollDismissesKeyboard(.interactively)
        .sharedFocus($focusedField, host: host)
        .lookupFormProblemAnnouncement(
            for: form.problem,
            saveFailedMessage: form.saveFailedMessage
        )
        .accessibilityIdentifier(BLAccessibilityID.FeeItemEdit.root)
        .navigationTitle(Text(form.title))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            formToolbar
        }
    }

    /// 名稱欄
    var nameSection: some View {
        Section {
            BLTextField(
                LookupCatalogKind.feeItem.nameFieldPlaceholder,
                text: name,
                focus: $focusedField,
                equals: .name
            )
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .accessibilityIdentifier(BLAccessibilityID.FeeItemEdit.nameField)
        }
    }

    /// 算法、比例基準與尾數處理
    var calculationSection: some View {
        Section {
            Picker(selection: calculation) {
                ForEach(FeeCalculation.allCases, id: \.self) {
                    Text($0.title)
                }
            } label: {
                Text("orders.lookup.label.feeItemCalculation")
            }
            .accessibilityIdentifier(BLAccessibilityID.FeeItemEdit.calculationPicker)

            // 基準只對比例有意義，固定金額隱藏此欄
            if form.showsRateBase {
                Picker(selection: rateBase) {
                    ForEach(FeeRateBase.allCases, id: \.self) {
                        Text($0.title)
                    }
                } label: {
                    Text("orders.lookup.label.feeItemRateBase")
                }
                .accessibilityIdentifier(BLAccessibilityID.FeeItemEdit.rateBasePicker)
            }

            Picker(selection: rounding) {
                ForEach(FeeRounding.allCases, id: \.self) {
                    Text($0.title)
                }
            } label: {
                Text("orders.lookup.label.feeItemRounding")
            }
            .accessibilityIdentifier(BLAccessibilityID.FeeItemEdit.roundingPicker)
        }
    }

    /// 預設值欄與單位說明
    var valueSection: some View {
        Section {
            valueField
        } footer: {
            Text("orders.lookup.message.feeItemValueHint")
                .font(LKFont.footnote)
                .foregroundStyle(LKColor.textSecondary)
        }
    }

    /// 預設值欄；數值讀不懂時顯示「—」，不提供編輯
    @ViewBuilder
    var valueField: some View {
        if let value {
            BLNumberField(
                "orders.lookup.label.feeItemDefaultValue",
                value: value,
                format: .number.precision(.fractionLength(0...2)).grouping(.never),
                focus: $focusedField,
                equals: .value
            )
            .keyboardType(.decimalPad)
            .accessibilityIdentifier(BLAccessibilityID.FeeItemEdit.valueField)
        } else {
            Text(verbatim: "—")
                .accessibilityIdentifier(BLAccessibilityID.FeeItemEdit.valueField)
                .accessibilityLabel(Text("orders.lookup.label.feeItemDefaultValue"))
                .accessibilityValue(Text(verbatim: "—"))
        }
    }

    /// 取消、送出與數字鍵盤的完成鍵
    @ToolbarContentBuilder
    var formToolbar: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button("common.action.cancel") {
                send(FeeItemManagementIntent.CancelButtonTapped.shared)
            }
            .disabled(form.isSaving)
            .accessibilityIdentifier(BLAccessibilityID.FeeItemEdit.cancelButton)
        }

        ToolbarItem(placement: .confirmationAction) {
            Button {
                send(FeeItemManagementIntent.SaveButtonTapped.shared)
            } label: {
                Image(systemName: "checkmark")
            }
            .buttonStyle(.borderedProminent)
            .disabled(!form.canSubmit)
            .accessibilityLabel(Text(form.submitTitle))
            .accessibilityIdentifier(BLAccessibilityID.FeeItemEdit.saveButton)
        }

        // 只有預設值欄位使用數字鍵盤，聚焦時才顯示完成鍵
        if host.focusedField == .value {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()

                Button {
                    host.focusedField = nil
                } label: {
                    Image(systemName: "checkmark")
                }
                .accessibilityLabel(Text("common.action.button.done"))
                .accessibilityIdentifier(BLAccessibilityID.Common.keyboardDoneButton)
            }
        }
    }

    /// 捨棄確認的捨棄與繼續編輯按鈕
    @ViewBuilder
    var discardButtons: some View {
        Button("orders.list.label.discardChanges", role: .destructive) {
            send(FeeItemManagementIntent.DiscardConfirmed.shared)
        }

        Button("orders.list.label.keepEditing", role: .cancel) {}
    }

    /// 合併確認的三個選項：保留既有設定、改用表單上的設定與取消
    @ViewBuilder
    var mergeButtons: some View {
        Button("orders.lookup.label.mergeKeepExisting") {
            send(FeeItemManagementIntent.MergeKeepingExistingConfirmed.shared)
        }

        Button("orders.lookup.label.mergeUseEdited") {
            send(FeeItemManagementIntent.MergeUsingEditedConfirmed.shared)
        }

        Button("common.action.cancel", role: .cancel) {}
    }
}

// MARK: - Nested Types

private extension FeeItemEditFormSheet {

    /// 這個表單送給共用 Store 的意圖
    typealias FeeItemManagementIntent
        = SharedPresentation.lookups.feeitems.FeeItemManagementIntent
}

// MARK: - Private Method

private extension FeeItemEditFormSheet {

    /// 目前的表單；Store 已經清掉時是呈現 sheet 時的內容
    var form: FeeItemEditForm {
        host.viewState.form ?? presentedForm
    }

    /// 名稱欄的綁定
    var name: Binding<String> {
        binding({ $0.name }, send: { FeeItemManagementIntent.NameChanged(name: $0) })
    }

    /// 計算方式的綁定
    var calculation: Binding<FeeCalculation> {
        binding(
            { $0.calculation },
            send: {
                FeeItemManagementIntent.CalculationSelected(calculation: $0.sharedFeeCalculation)
            }
        )
    }

    /// 比例基準的綁定
    var rateBase: Binding<FeeRateBase> {
        binding(
            { $0.rateBase },
            send: { FeeItemManagementIntent.RateBaseSelected(rateBase: $0.sharedFeeRateBase) }
        )
    }

    /// 尾數處理的綁定
    var rounding: Binding<FeeRounding> {
        binding(
            { $0.rounding },
            send: { FeeItemManagementIntent.RoundingSelected(rounding: $0.sharedFeeRounding) }
        )
    }

    /// 預設值欄的綁定；數值讀不懂時為 `nil`
    var value: Binding<Decimal>? {
        guard let value = form.value else {
            return nil
        }
        // 輸入欄移除之前數值才變成讀不懂時，維持最後讀得懂的數值，不當成 0
        return binding(
            { $0.value ?? value },
            send: { FeeItemManagementIntent.ValueChanged(value: CanonicalDecimal($0).text) }
        )
    }

    /// 新訂單自動帶入的綁定
    var appliesToNewOrders: Binding<Bool> {
        binding(
            { $0.appliesToNewOrders },
            send: { FeeItemManagementIntent.AppliesToNewOrdersChanged(isOn: $0) }
        )
    }

    /// 捨棄確認的呈現綁定；選擇捨棄時 Store 已經清掉表單，只在繼續編輯時通知
    var isDiscardConfirmationPresented: Binding<Bool> {
        confirmation(
            { $0.isDiscardConfirmationPresented },
            cancel: { FeeItemManagementIntent.DiscardCancelled.shared }
        )
    }

    /// 合併確認的呈現綁定；選擇合併時 Store 已經開始存檔，只在取消時通知
    var isMergeConfirmationPresented: Binding<Bool> {
        confirmation(
            { $0.isMergeConfirmationPresented },
            cancel: { FeeItemManagementIntent.MergeCancelled.shared }
        )
    }

    /// 建立表單欄位的綁定，讀的是宿主目前的值，寫入時送出意圖
    ///
    /// - Parameters:
    ///   - read: 從表單取出欄位
    ///   - makeIntent: 把寫入的值包成意圖
    /// - Returns: 寫入後立即讀回新值的綁定
    func binding<Value: Sendable>(
        _ read: @escaping @MainActor (_ form: FeeItemEditForm) -> Value,
        send makeIntent: @escaping @MainActor (_ value: Value) -> any FeeItemManagementIntent
    ) -> Binding<Value> {
        host.binding(
            { read($0.form ?? presentedForm) },
            send: makeIntent
        )
    }

    /// 建立確認框的呈現綁定，確認框仍在詢問時關閉才送出取消
    ///
    /// - Parameters:
    ///   - read: 從表單取出確認框是否呈現
    ///   - makeIntent: 建立取消確認的意圖
    /// - Returns: 確認框的呈現綁定
    func confirmation(
        _ read: @escaping @MainActor (_ form: FeeItemEditForm) -> Bool,
        cancel makeIntent: @escaping @MainActor () -> any FeeItemManagementIntent
    ) -> Binding<Bool> {
        Binding {
            // 只看 Store 目前的表單：清掉後不能沿用 `presentedForm`，否則確認框不會關閉
            guard let form = host.viewState.form else {
                return false
            }
            return read(form)
        } set: { isPresented in
            guard !isPresented, let form = host.viewState.form, read(form) else {
                return
            }
            send(makeIntent())
        }
    }
}

// MARK: - Preview

#if DEBUG

/// 組出預覽用的費用項目表單
///
/// - Parameter form: 預覽顯示的固定內容
/// - Returns: 費用項目表單
@MainActor private func formPreview(_ form: FeeItemEditForm) -> some View {
    FeeItemEditFormSheet(
        host: FeeItemManagementStoreFactory.Handle(fixed: .makeSample(form: form)).host,
        presentedForm: form,
        send: { _ in }
    )
}

#Preview("新增費用項目") {
    formPreview(.makeSample())
}

#Preview("編輯費用項目") {
    formPreview(.sample)
}

#Preview("費用項目已在別處修改") {
    formPreview(
        .makeSample(
            originalName: "平台手續費",
            name: "金流手續費",
            calculation: .rate,
            value: 5,
            hasUnsavedChanges: true,
            problem: .changedElsewhere
        )
    )
}

#endif
