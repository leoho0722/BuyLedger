//
//  OrderEditFormContent.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI

/// 訂單表單可以編輯時的十一個區段
struct OrderEditFormContent: View {

    // MARK: - Properties

    /// 訂單編輯表單共用 Store 的宿主，提供輸入元件的綁定
    let host: OrderEditStoreFactory.Host

    /// 表單目前顯示的內容
    let editor: OrderEditEditor

    /// 把使用者的操作交給訂單表單的共用 Store
    let send: OrderEditStoreFactory.Send

    /// 匯入選取的照片
    let photoService: PhotoService

    /// 讀取並核對照片
    let photoLoader: OrderPhotoLoader

    /// 表單共用的鍵盤焦點綁定
    let focusedField: FocusState<OrderEditViewState.FocusedField?>.Binding

    /// 點擊照片縮圖，參數是照片的位置
    let onPhotoTapped: (_ index: Int) -> Void

    // MARK: - Body

    /// 組合表單區段；儲存期間不能修改
    var body: some View {
        Form {
            if host.viewState.isReferenceLoadFailed {
                referenceFailureSection
            }

            Group {
                formSections
            }
            .disabled(host.viewState.isSaving)
        }
        .blReadableScrollContent(.form)
        .formStyle(.grouped)
        .accessibilityIdentifier(BLAccessibilityID.OrderEdit.root)
        .scrollDismissesKeyboard(.interactively)
    }
}

// MARK: - Private Views

private extension OrderEditFormContent {

    /// 選擇器的選項沒有讀到時的說明與重試
    var referenceFailureSection: some View {
        Section {
            Label(
                "orders.lookup.message.optionsLoadFailed",
                systemImage: "exclamationmark.triangle"
            )
            .font(LKFont.subhead)
            .foregroundStyle(LKColor.textSecondary)

            Button("common.action.button.retry") {
                send(SharedPresentation.orderedit.OrderEditIntent.RetryRequested.shared)
            }
            .accessibilityIdentifier(BLAccessibilityID.OrderEdit.referenceRetryButton)
        }
    }

    /// 依視覺順序排列的十一個表單區段，手續費區沒有費用時不顯示
    @ViewBuilder
    var formSections: some View {
        OrderEditBasicSection(
            editor: editor,
            bindings: bindings,
            send: send,
            focusedField: focusedField
        )

        OrderEditStatusSection(editor: editor, bindings: bindings, send: send)

        OrderEditPaymentSection(editor: editor, bindings: bindings, focusedField: focusedField)

        OrderEditCampaignSection(editor: editor, bindings: bindings, send: send)

        OrderEditCostSection(bindings: bindings, focusedField: focusedField)

        OrderEditFeesSection(
            editor: editor,
            bindings: bindings,
            send: send,
            focusedField: focusedField
        )

        OrderEditOtherCostsSection(
            editor: editor,
            bindings: bindings,
            send: send,
            focusedField: focusedField
        )

        OrderEditItemsSection(
            editor: editor,
            bindings: bindings,
            send: send,
            focusedField: focusedField
        )

        OrderEditNotesSection(notes: bindings.notes, focusedField: focusedField)

        OrderEditPhotosSection(
            gallery: editor.photos,
            photoLoader: photoLoader,
            send: send,
            onPhotosPicked: { photoService.startImport(of: $0, to: host) },
            onPhotoTapped: onPhotoTapped
        )

        OrderEditOriginalSection(displayID: editor.originalDisplayID)
    }
}

// MARK: - Private Method

private extension OrderEditFormContent {

    /// 各區段輸入元件的綁定
    var bindings: OrderEditBindings {
        OrderEditBindings(host: host, editor: editor)
    }
}

// MARK: - Preview

#if DEBUG

#Preview("選項沒有讀到") {
    @Previewable @FocusState var focusedField: OrderEditViewState.FocusedField?

    OrderEditFormContent(
        host: OrderEditStoreFactory.Handle(fixed: .makeSample(isReferenceLoadFailed: true)).host,
        editor: .sample,
        send: { _ in },
        photoService: .previewValue,
        photoLoader: OrderPhotoLoader(photosByHash: [:]),
        focusedField: $focusedField,
        onPhotoTapped: { _ in }
    )
}

#endif
