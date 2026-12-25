//
//  OrderEditView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/1.
//

import BuyLedgerSharedPresentation
import SwiftUI

/// 新增、編輯訂單與確認合併共用的表單畫面
struct OrderEditView: View {

    // MARK: - Properties

    /// 只有畫面知道的目的地：照片檢視器，或新增付款方式之後要留著的選擇器
    @State private var localRoute: OrderEditRoute?

    /// 關閉之前顯示的階段；`Store` 關閉後只留下已關閉，關閉動畫期間要靠它維持原本的畫面
    @State private var phaseBeforeClosing: OrderEditViewState.Phase?

    /// 訂單編輯表單共用 Store 的宿主，提供畫面的值、焦點與輸入元件的綁定
    let host: OrderEditStoreFactory.Host

    /// 把使用者的操作交給訂單編輯表單的共用 Store
    let send: OrderEditStoreFactory.Send

    /// 匯入選取的照片
    let photoService: PhotoService

    /// 讀取並核對照片
    let photoLoader: OrderPhotoLoader

    /// 鍵盤焦點，實際狀態由宿主的 `focusedField` 持有
    @FocusState private var focusedField: OrderEditViewState.FocusedField?

    // MARK: - Body

    /// 組合目前階段的內容、導覽與畫面層級的互動
    var body: some View {
        NavigationStack(path: routePath) {
            screenContent
                .navigationTitle(Text(host.viewState.title))
                .toolbarTitleDisplayMode(.inline)
                .toolbar {
                    editorToolbar
                }
                .navigationDestination(for: OrderEditRoute.self) { route in
                    destination(for: route)
                }
                .alert(
                    "orders.list.label.discardChanges",
                    isPresented: isDiscardConfirmationPresented
                ) {
                    discardButtons
                } message: {
                    Text("orders.edit.message.orderHasUnsaved")
                }
                .orderEditFailureAlert(problemMessage) {
                    send(OrderEditIntent.ProblemDismissed.shared)
                }
                .orderEditFailureAlert(additionFailureMessage(isPushed: false)) {
                    dismissAdditionFailure()
                }
        }
        // 有未儲存變更時阻擋下滑關閉，取消鍵由共用 Store 決定要不要詢問
        .interactiveDismissDisabled(host.viewState.isDismissDisabled)
        .onChange(of: host.viewState.phase) { previous, current in
            guard current == .closed else {
                return
            }
            phaseBeforeClosing = previous
        }
    }
}

// MARK: - Private Views

private extension OrderEditView {

    /// 依目前的階段顯示表單、讀取結果或衝突
    @ViewBuilder
    var screenContent: some View {
        switch displayedPhase {
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .editing, .saving, .saved, .closed:
            form

        case .loadFailed:
            BLLoadFailureView(
                message: "common.general.message.contentNotOpened",
                onRetry: {
                    send(OrderEditIntent.RetryRequested.shared)
                },
                retryIdentifier: BLAccessibilityID.OrderEdit.loadFailureRetryButton
            )
            .accessibilityIdentifier(BLAccessibilityID.OrderEdit.loadFailure)

        case .missing:
            closedOnlyMessage(
                title: "common.ui.label.unableLoad",
                message: "common.general.message.itemAlreadyRemoved"
            )

        case .conflict(let fields):
            OrderEditConflictView(fields: fields, photoLoader: photoLoader, send: send)

        case .deleted:
            closedOnlyMessage(
                title: "common.general.label.changeNotSaved",
                message: "orders.general.message.orderNoLongerExists"
            )

        case .sourcesChanged:
            closedOnlyMessage(
                title: "common.general.label.changeNotSaved",
                message: "orders.edit.message.mergeSourcesChanged"
            )
        }
    }

    /// 可以編輯的表單
    @ViewBuilder
    var form: some View {
        if let editor = host.viewState.editor {
            OrderEditFormContent(
                host: host,
                editor: editor,
                send: send,
                photoService: photoService,
                photoLoader: photoLoader,
                focusedField: $focusedField,
                onPhotoTapped: {
                    localRoute = .photoViewer(index: $0)
                }
            )
            .sharedFocus($focusedField, host: host)
        }
    }

    /// 不能繼續編輯、只能關閉時的說明
    ///
    /// - Parameters:
    ///   - title: 發生了什麼
    ///   - message: 原因與接下來能做的事
    /// - Returns: 置中的說明
    func closedOnlyMessage(
        title: LocalizedStringResource,
        message: LocalizedStringResource
    ) -> some View {
        ContentUnavailableView {
            Label(title, systemImage: "exclamationmark.triangle")
        } description: {
            Text(message)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(BLAccessibilityID.OrderEdit.closedOnlyMessage)
    }

    /// 推入的選擇器或照片檢視器；新增選項失敗的說明要掛在最上層的畫面
    ///
    /// - Parameter route: 推入的目的地
    /// - Returns: 目的地的畫面
    @ViewBuilder
    func destination(for route: OrderEditRoute) -> some View {
        if let editor = host.viewState.editor {
            OrderEditPickerDestination(
                route: route,
                editor: editor,
                photoLoader: photoLoader,
                send: send,
                onSelectionFinished: {
                    localRoute = nil
                },
                onAddOption: { draft in
                    addOption(draft)
                }
            )
            .orderEditFailureAlert(additionFailureMessage(isPushed: true)) {
                dismissAdditionFailure()
            }
        }
    }

    /// 取消、儲存與數字鍵盤完成鍵
    @ToolbarContentBuilder
    var editorToolbar: some ToolbarContent {
        if displayedPhase.showsCloseButton {
            ToolbarItem(placement: .cancellationAction) {
                Button {
                    send(OrderEditIntent.CancelTapped.shared)
                } label: {
                    Image(systemName: "xmark")
                }
                .accessibilityLabel(Text(closeButtonLabel))
                .accessibilityIdentifier(BLAccessibilityID.OrderEdit.cancelButton)
                .disabled(host.viewState.isSaving)
            }
        }

        if displayedPhase.showsSaveButton {
            ToolbarItem(placement: .confirmationAction) {
                Button {
                    send(OrderEditIntent.SaveTapped.shared)
                } label: {
                    Image(systemName: "checkmark")
                }
                .buttonStyle(.borderedProminent)
                .accessibilityLabel(Text("orders.edit.button.save"))
                .accessibilityIdentifier(BLAccessibilityID.OrderEdit.saveButton)
                .keyboardShortcut(.defaultAction)
                .disabled(!host.viewState.canSave)
            }
        }

        // 文字欄位有換行鍵，只有數字鍵盤需要完成鍵
        if host.focusedField?.isNumeric == true {
            ToolbarItemGroup(placement: .keyboard) {
                Spacer()

                Button {
                    host.focusedField = nil
                } label: {
                    Image(systemName: "checkmark")
                }
                .accessibilityIdentifier(BLAccessibilityID.Common.keyboardDoneButton)
                .accessibilityLabel(Text("common.action.button.done"))
            }
        }
    }

    /// 捨棄確認的捨棄與繼續編輯按鈕
    @ViewBuilder
    var discardButtons: some View {
        Button("orders.list.label.discardChanges", role: .destructive) {
            send(OrderEditIntent.DiscardConfirmed.shared)
        }

        Button("orders.list.label.keepEditing", role: .cancel) {}
    }
}

// MARK: - Nested Types

private extension OrderEditView {

    /// 這個表單送給共用 Store 的意圖
    typealias OrderEditIntent = SharedPresentation.orderedit.OrderEditIntent
}

// MARK: - Private Method

private extension OrderEditView {

    /// 畫面要顯示哪一個階段的內容
    var displayedPhase: OrderEditViewState.Phase {
        host.viewState.displayedPhase(beforeClosing: phaseBeforeClosing)
    }

    /// 關閉鈕的無障礙名稱；沒有內容可以取消時是「關閉」
    var closeButtonLabel: LocalizedStringResource {
        displayedPhase.showsSaveButton ? "common.action.cancel" : "common.action.label.close"
    }

    /// 沒有存成功的說明；沒有失敗時為 `nil`
    var problemMessage: LocalizedStringResource? {
        host.viewState.problem?.message
    }

    /// 選擇器與照片檢視器的導覽路徑，一次最多一個
    var routePath: Binding<[OrderEditRoute]> {
        Binding {
            host.viewState.visibleRoute(localRoute: localRoute).map { [$0] } ?? []
        } set: { path in
            guard path.isEmpty else {
                return
            }
            localRoute = nil
            if host.viewState.presentedPicker != nil {
                send(OrderEditIntent.PickerDismissed.shared)
            }
        }
    }

    /// 捨棄確認的呈現綁定；選擇捨棄時共用 Store 已經結束詢問，只在繼續編輯時送出
    var isDiscardConfirmationPresented: Binding<Bool> {
        Binding {
            host.viewState.isDiscardConfirmationPresented
        } set: { isPresented in
            guard !isPresented, host.viewState.isDiscardConfirmationPresented else {
                return
            }
            send(OrderEditIntent.DiscardDismissed.shared)
        }
    }

    /// 這一層畫面要顯示的新增失敗說明；同一個說明只交給目前最上層的畫面
    ///
    /// - Parameter isPushed: 是否為推入的目的地
    /// - Returns: 要顯示的說明；沒有失敗或由另一層顯示時為 `nil`
    func additionFailureMessage(isPushed: Bool) -> LocalizedStringResource? {
        let hasPushedScreen = host.viewState.visibleRoute(localRoute: localRoute) != nil
        guard hasPushedScreen == isPushed else {
            return nil
        }
        return host.viewState.addOptionFailureMessage
    }

    /// 新增選擇器裡填好的主檔選項
    ///
    /// - Parameter draft: 要新增的選項
    func addOption(_ draft: OrderEditOptionDraft) {
        localRoute = draft.routeAfterSubmission
        for intent in draft.submissionIntents {
            send(intent)
        }
    }

    /// 使用者看過新增失敗的說明後放棄這次新增；名稱在選擇器裡輸入，沒有要保留的內容
    func dismissAdditionFailure() {
        send(OrderEditIntent.AddOptionCancelled.shared)
        send(OrderEditIntent.AddOptionDiscardConfirmed.shared)
    }
}

// MARK: - Preview

#if DEBUG

#Preview("orders.list.label.newOrder") {
    OrderEditView(
        host: OrderEditStoreFactory.Handle(fixed: .sample).host,
        send: { _ in },
        photoService: .previewValue,
        photoLoader: .fixed()
    )
}

#Preview("訂單已在別處更新") {
    OrderEditView(
        host: OrderEditStoreFactory.Handle(
            fixed: .makeSample(
                phase: .conflict(fields: [
                    OrderEditConflictField(
                        id: "chargedAmount",
                        title: "orders.edit.label.customerPayment",
                        current: .amount(3_200),
                        entered: .amount(3_500)
                    ),
                ]),
                isNewOrder: false
            )
        ).host,
        send: { _ in },
        photoService: .previewValue,
        photoLoader: .fixed()
    )
}

#Preview("訂單讀取失敗") {
    OrderEditView(
        host: OrderEditStoreFactory.Handle(
            fixed: .makeSample(phase: .loadFailed, isNewOrder: false, editor: nil)
        ).host,
        send: { _ in },
        photoService: .previewValue,
        photoLoader: .fixed()
    )
}

#endif
