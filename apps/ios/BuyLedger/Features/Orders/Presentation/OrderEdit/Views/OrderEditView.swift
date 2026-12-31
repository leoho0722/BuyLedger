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

    /// 只有畫面知道的目的地：照片檢視器
    @State private var localRoute: OrderEditRoute?

    /// 最近一次的新增內容；共用 Store 結束新增後就沒有內容，頁面返回期間要靠它維持原本的輸入
    @State private var lastAddOption: OrderEditAddOption?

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
        }
        // 新增選項的失敗可能在選擇器開著時才發生，掛在導覽堆疊外才不會被推入的畫面擋住
        .orderEditFailureAlert(problemMessage) {
            send(OrderEditIntent.ProblemDismissed.shared)
        }
        // 有未儲存變更時阻擋下滑關閉，取消鍵由共用 Store 決定要不要詢問
        .interactiveDismissDisabled(host.viewState.isDismissDisabled)
        .onChange(of: host.viewState.phase) { previous, current in
            guard current == .closed else {
                return
            }
            phaseBeforeClosing = previous
        }
        .onChange(of: host.viewState.addOption) { _, current in
            // 有內容時就先記下；等到結束才記，返回的第一次更新會沒有內容
            guard let current else {
                return
            }
            lastAddOption = current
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
            // 名稱欄在推入的新增選項頁上，由那一頁跟隨
            .sharedFocus($focusedField, host: host, excluding: .newOptionName)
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

    /// 推入的選擇器、新增選項頁或照片檢視器
    ///
    /// - Parameter route: 推入的目的地
    /// - Returns: 目的地的畫面
    @ViewBuilder
    func destination(for route: OrderEditRoute) -> some View {
        if let editor = host.viewState.editor {
            switch route {
            case .addOption(let kind):
                OrderEditAddOptionView(
                    kind: kind,
                    addOption: displayedAddOption,
                    bindings: OrderEditBindings(
                        host: host,
                        editor: editor,
                        addOption: displayedAddOption
                    ),
                    send: send
                )

            case .picker, .photoViewer:
                OrderEditPickerDestination(
                    route: route,
                    editor: editor,
                    photoLoader: photoLoader,
                    send: send,
                    onAddOption: {
                        send(OrderEditIntent.AddOptionTapped(kind: $0.sharedKind))
                    }
                )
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
                .disabled(!host.viewState.canClose)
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

    /// 新增選項頁要顯示的內容；新增結束、頁面返回的期間沿用結束之前的內容
    var displayedAddOption: OrderEditAddOption? {
        host.viewState.addOption ?? lastAddOption
    }

    /// 關閉鈕的無障礙名稱；沒有內容可以取消時是「關閉」
    var closeButtonLabel: LocalizedStringResource {
        displayedPhase.showsSaveButton ? "common.action.cancel" : "common.action.label.close"
    }

    /// 沒有存成功的說明；沒有失敗時為 `nil`
    var problemMessage: LocalizedStringResource? {
        host.viewState.problem?.message
    }

    /// 選擇器、新增選項頁與照片檢視器的導覽路徑，只有按返回會寫入
    var routePath: Binding<[OrderEditRoute]> {
        Binding {
            host.viewState.visiblePath(localRoute: localRoute)
        } set: { path in
            if path.isEmpty {
                localRoute = nil
            }
            for intent in host.viewState.leaveIntents(to: path) {
                send(intent)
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
            send(OrderEditIntent.DiscardCancelled.shared)
        }
    }
}

// MARK: - Preview

#if DEBUG

#Preview("orders.list.label.newOrder") {
    OrderEditView(
        host: OrderEditStoreFactory.Handle(fixed: .sample).host,
        send: { _ in },
        photoService: .previewValue,
        photoLoader: OrderPhotoLoader(photosByHash: [:])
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
        photoLoader: OrderPhotoLoader(photosByHash: [:])
    )
}

#Preview("訂單讀取失敗") {
    OrderEditView(
        host: OrderEditStoreFactory.Handle(
            fixed: .makeSample(phase: .loadFailed, isNewOrder: false, editor: nil)
        ).host,
        send: { _ in },
        photoService: .previewValue,
        photoLoader: OrderPhotoLoader(photosByHash: [:])
    )
}

#endif
