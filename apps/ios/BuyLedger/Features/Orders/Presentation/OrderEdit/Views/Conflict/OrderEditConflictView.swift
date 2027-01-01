//
//  OrderEditConflictView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI

/// 訂單已在別處更新而沒有儲存時，並列兩邊的內容，由使用者決定如何繼續
struct OrderEditConflictView: View {

    // MARK: - Properties

    /// 在別處改過的欄位；只有內容相同的更新時為空陣列
    let fields: [OrderEditConflictField]

    /// 讀取並核對照片
    let photoLoader: OrderPhotoLoader

    /// 把使用者的操作交給訂單表單的共用 Store
    let send: OrderEditStoreFactory.Send

    // MARK: - Body

    /// 依序顯示說明、每個欄位的兩份內容與兩個選擇
    var body: some View {
        Form {
            noticeSection

            ForEach(fields) { field in
                fieldSection(field)
            }

            actionSection
        }
        .blReadableScrollContent(.form)
        .formStyle(.grouped)
        .accessibilityIdentifier(BLAccessibilityID.OrderEdit.conflict)
    }
}

// MARK: - Private Views

private extension OrderEditConflictView {

    /// 為什麼沒有儲存，以及以最新內容繼續時會留下什麼
    var noticeSection: some View {
        Section {
            VStack(alignment: .leading, spacing: LKSpacing.spacing8) {
                Label("orders.edit.title.conflict", systemImage: "exclamationmark.triangle")
                    .font(LKFont.headline)
                    .accessibilityAddTraits(.isHeader)

                Text("orders.edit.message.conflictNotice")
                    .font(LKFont.subhead)
                    .foregroundStyle(LKColor.textSecondary)
            }
        }
    }

    /// 以最新內容繼續，或捨棄輸入的內容並關閉表單
    var actionSection: some View {
        Section {
            Button("orders.edit.button.continueWithLatest") {
                send(SharedPresentation.orderedit.OrderEditIntent.ConflictContinueTapped.shared)
            }
            .accessibilityIdentifier(BLAccessibilityID.OrderEdit.conflictContinueButton)

            Button("orders.edit.button.discardMyChanges", role: .destructive) {
                send(SharedPresentation.orderedit.OrderEditIntent.ConflictDiscardTapped.shared)
            }
            .accessibilityIdentifier(BLAccessibilityID.OrderEdit.conflictDiscardButton)
        }
    }

    /// 一個欄位目前的內容與使用者輸入的內容
    ///
    /// - Parameter field: 在別處改過的欄位
    /// - Returns: 以欄位名稱為標題的區段
    func fieldSection(_ field: OrderEditConflictField) -> some View {
        Section {
            OrderEditConflictValueRow(
                title: "orders.edit.label.conflictCurrent",
                value: field.current,
                photoLoader: photoLoader
            )

            OrderEditConflictValueRow(
                title: "orders.edit.label.conflictEntered",
                value: field.entered,
                photoLoader: photoLoader
            )
        } header: {
            Text(field.title)
        }
    }
}

// MARK: - Preview

#if DEBUG

#Preview("一般欄位與費用") {
    OrderEditConflictView(
        fields: [
            OrderEditConflictField(
                id: "chargedAmount",
                title: "orders.edit.label.customerPayment",
                current: .amount(3_200),
                entered: .amount(3_500)
            ),
            OrderEditConflictField(
                id: "notes",
                title: "orders.detail.label.notes",
                current: .text("改寄超商"),
                entered: .text("")
            ),
            OrderEditConflictField(
                id: "fees",
                title: "orders.lookup.label.feeItem",
                current: .fees([OrderEditFee(name: "平台手續費", calculation: .rate, value: 5)]),
                entered: .fees([])
            ),
        ],
        photoLoader: OrderPhotoLoader(photosByHash: [:]),
        send: { _ in }
    )
}

#Preview("沒有不同的欄位") {
    OrderEditConflictView(
        fields: [],
        photoLoader: OrderPhotoLoader(photosByHash: [:]),
        send: { _ in }
    )
}

#endif
