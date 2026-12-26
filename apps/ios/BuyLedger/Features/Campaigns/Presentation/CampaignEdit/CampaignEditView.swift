//
//  CampaignEditView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/30.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI

/// 新增或編輯開團的表單
struct CampaignEditView: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 開團表單共用 Store 的宿主，提供畫面的值、焦點與輸入元件的綁定
    let host: CampaignEditFormStoreFactory.Host

    /// 把使用者的操作交給開團表單的共用 Store
    let send: @MainActor (
        _ intent: any SharedPresentation.campaigns.CampaignEditFormIntent
    ) -> Void

    /// 鍵盤焦點，實際狀態由宿主的 `focusedField` 持有
    @FocusState private var focusedField: CampaignEditFormViewState.FocusedField?

    // MARK: - Body

    /// 組合表單區段、工具列與捨棄確認
    var body: some View {
        NavigationStack {
            formContent
                .blFormProblemFeedback(host.viewState.problemNotice(locale: locale))
                .navigationTitle(Text(host.viewState.title))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    cancelToolbarItem

                    saveToolbarItem
                }
        }
        .interactiveDismissDisabled(host.viewState.isDismissDisabled)
        .alert(
            "orders.list.label.discardChanges",
            isPresented: isDiscardConfirmationPresented
        ) {
            discardButtons
        } message: {
            Text("campaigns.edit.message.campaignHasUnsaved")
        }
    }
}

// MARK: - Private Views

private extension CampaignEditView {

    /// 依讀取進度顯示讀取中、讀取失敗或輸入欄位
    @ViewBuilder
    var formContent: some View {
        switch host.viewState.phase {
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .loadFailed:
            BLLoadFailureView(
                message: "common.general.message.contentNotOpened",
                onRetry: {
                    send(CampaignEditFormIntent.RetryRequested.shared)
                },
                retryIdentifier: BLAccessibilityID.CampaignEdit.loadFailureRetryButton
            )
            .accessibilityIdentifier(BLAccessibilityID.CampaignEdit.loadFailure)

        case .ready:
            form
        }
    }

    /// 開團資訊、備註與沒有存成功的原因
    var form: some View {
        Form {
            campaignInfoSection
                .disabled(host.viewState.isSaving)

            CampaignEditNotesSection(notes: notes, focusedField: $focusedField)
                .disabled(host.viewState.isSaving)

            if let problem = host.viewState.problem {
                CampaignEditProblemSection(problem: problem, onLoadLatest: onLoadLatest)
            }
        }
        .blReadableScrollContent(.form)
        .accessibilityIdentifier(BLAccessibilityID.CampaignEdit.root)
        .scrollDismissesKeyboard(.interactively)
        .sharedFocus($focusedField, host: host)
    }

    /// 開團名稱、日期、狀態與訂購提醒的輸入欄位
    var campaignInfoSection: some View {
        Section("campaigns.detail.label.campaignInformation") {
            BLTextField(
                "orders.detail.label.campaignName",
                text: name,
                focus: $focusedField,
                equals: .name
            )
            .textContentType(nil)
            .accessibilityIdentifier(BLAccessibilityID.CampaignEdit.nameField)

            if host.viewState.isNameTaken {
                Text("campaigns.edit.message.anotherCampaignAlready")
                    .font(LKFont.footnote)
                    .foregroundStyle(LKColor.dangerInk)
                    .id(BLFormProblemNotice.Row.rejection)
            }

            // 沿用訂單編輯頁的做法：`DatePicker` 明確指定 `locale`，避免退回開發語言而顯示英文
            DatePicker(
                "campaigns.detail.label.openingDate",
                selection: openDate,
                displayedComponents: .date
            )
            .environment(\.locale, locale)
            .accessibilityIdentifier(BLAccessibilityID.CampaignEdit.openDatePicker)

            DatePicker(
                "campaigns.detail.label.closeDate",
                selection: closeDate,
                displayedComponents: .date
            )
            .environment(\.locale, locale)
            .accessibilityIdentifier(BLAccessibilityID.CampaignEdit.closeDatePicker)

            Picker("orders.list.label.status", selection: status) {
                ForEach(CampaignStatus.allCases) {
                    Text($0.title)
                        .tag($0)
                }
            }

            Toggle("campaigns.detail.label.orderReminder", isOn: wantsReminder)
                .accessibilityIdentifier(BLAccessibilityID.CampaignEdit.reminderToggle)

            if host.viewState.draft.wantsReminder {
                DatePicker(
                    "campaigns.detail.label.reminderTime",
                    selection: reminderTimestamp,
                    displayedComponents: [.date, .hourAndMinute]
                )
                .environment(\.locale, locale)
                .accessibilityIdentifier(BLAccessibilityID.CampaignEdit.reminderDatePicker)
            }
        }
    }

    /// 送出關閉意圖，是否顯示捨棄確認由共用 Store 決定
    var cancelToolbarItem: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button {
                send(CampaignEditFormIntent.CloseRequested.shared)
            } label: {
                Image(systemName: "xmark")
            }
            .accessibilityLabel(Text("common.action.cancel"))
            .accessibilityIdentifier(BLAccessibilityID.CampaignEdit.cancelButton)
            .disabled(host.viewState.isSaving)
        }
    }

    /// 名稱有效時可送出儲存意圖，重名由共用 Store 在寫入時驗證
    var saveToolbarItem: some ToolbarContent {
        ToolbarItem(placement: .confirmationAction) {
            Button {
                send(CampaignEditFormIntent.SaveTapped.shared)
            } label: {
                Image(systemName: "checkmark")
            }
            .buttonStyle(.borderedProminent)
            .accessibilityLabel(Text("orders.edit.button.save"))
            .accessibilityIdentifier(BLAccessibilityID.CampaignEdit.saveButton)
            .disabled(!host.viewState.canSave)
        }
    }

    /// 捨棄確認的捨棄與繼續編輯按鈕
    @ViewBuilder
    var discardButtons: some View {
        Button("orders.list.label.discardChanges", role: .destructive) {
            send(CampaignEditFormIntent.DiscardConfirmed.shared)
        }

        Button("orders.list.label.keepEditing", role: .cancel) {}
    }
}

// MARK: - Nested Types

private extension CampaignEditView {

    /// 這個表單送給共用 Store 的意圖
    typealias CampaignEditFormIntent = SharedPresentation.campaigns.CampaignEditFormIntent
}

// MARK: - Private Method

private extension CampaignEditView {

    /// 載入最新內容的處理；這時不能載入時為 `nil`
    var onLoadLatest: (() -> Void)? {
        guard host.viewState.canLoadLatest else {
            return nil
        }
        return {
            send(CampaignEditFormIntent.LatestContentRequested.shared)
        }
    }

    /// 開團名稱的綁定
    var name: Binding<String> {
        host.binding(
            { $0.draft.name },
            send: { CampaignEditFormIntent.NameChanged(name: $0) }
        )
    }

    /// 開團日期的綁定
    var openDate: Binding<Date> {
        host.binding(
            { $0.draft.openDate },
            send: {
                CampaignEditFormIntent.OpenDateChanged(epochMillis: EpochMilliseconds($0).value)
            }
        )
    }

    /// 結單日期的綁定
    var closeDate: Binding<Date> {
        host.binding(
            { $0.draft.closeDate },
            send: {
                CampaignEditFormIntent.CloseDateChanged(epochMillis: EpochMilliseconds($0).value)
            }
        )
    }

    /// 收單狀態的綁定
    var status: Binding<CampaignStatus> {
        host.binding(
            { $0.draft.status },
            send: { CampaignEditFormIntent.StatusSelected(status: $0.sharedCampaignStatus) }
        )
    }

    /// 訂購提醒開關的綁定
    var wantsReminder: Binding<Bool> {
        host.binding(
            { $0.draft.wantsReminder },
            send: { CampaignEditFormIntent.ReminderToggled(isEnabled: $0) }
        )
    }

    /// 訂購提醒時間的綁定
    var reminderTimestamp: Binding<Date> {
        host.binding(
            { $0.draft.reminderTimestamp },
            send: {
                CampaignEditFormIntent.ReminderTimeChanged(epochMillis: EpochMilliseconds($0).value)
            }
        )
    }

    /// 備註的綁定
    var notes: Binding<String> {
        host.binding(
            { $0.draft.notes },
            send: { CampaignEditFormIntent.NotesChanged(notes: $0) }
        )
    }

    /// 捨棄確認的呈現綁定；選擇捨棄時共用 Store 已經結束詢問，只在繼續編輯時送出
    var isDiscardConfirmationPresented: Binding<Bool> {
        Binding {
            host.viewState.isDiscardConfirmationPresented
        } set: { isPresented in
            guard !isPresented, host.viewState.isDiscardConfirmationPresented else {
                return
            }
            send(CampaignEditFormIntent.DiscardCancelled.shared)
        }
    }
}

// MARK: - Preview

#if DEBUG

#Preview("campaigns.list.label.addCampaign") {
    CampaignEditView(
        host: CampaignEditFormStoreFactory.Handle(fixed: .sample).host,
        send: { _ in }
    )
}

#Preview("開團已在別處修改") {
    CampaignEditView(
        host: CampaignEditFormStoreFactory.Handle(
            fixed: .makeSample(
                isNewCampaign: false,
                name: "四月韓國團",
                wantsReminder: true,
                problem: .changedElsewhere
            )
        ).host,
        send: { _ in }
    )
}

#Preview("開團讀取失敗") {
    CampaignEditView(
        host: CampaignEditFormStoreFactory.Handle(
            fixed: .makeSample(isNewCampaign: false, phase: .loadFailed)
        ).host,
        send: { _ in }
    )
}

#endif
