//
//  OrderMergeCandidateSheet.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/6/6.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI

/// 合併候選與照片挑選的 sheet
struct OrderMergeCandidateSheet: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 裝置的時區，候選訂單以它分日期
    @Environment(\.timeZone) private var timeZone

    /// 合併流程共用 Store 的宿主，提供畫面的值與搜尋框的綁定
    let host: OrderMergeStoreFactory.Host

    /// 把使用者的操作交給合併流程的共用 Store
    let send: @MainActor (
        _ intent: any SharedPresentation.ordermerge.OrderMergeIntent
    ) -> Void

    /// 讀取並核對要挑選的照片
    let photoLoader: OrderPhotoLoader

    // MARK: - Body

    /// 合併流程 sheet；候選選擇為根畫面
    var body: some View {
        NavigationStack(path: stepPath) {
            candidateList
                .navigationTitle(Text("orders.detail.label.mergeOrders"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        cancelButton
                    }
                }
                .navigationDestination(for: PushedStep.self) { _ in
                    photoSelectionStep
                }
        }
        .alert(
            "orders.list.label.operationFailed",
            isPresented: isNoticePresented,
            presenting: host.viewState.notice
        ) { _ in
            Button("orders.merge.label.ok", role: .cancel) {}
        } message: {
            Text($0.message)
        }
    }
}

// MARK: - Private Views

private extension OrderMergeCandidateSheet {

    /// 依讀取結果切換候選清單，並支援搜尋
    var candidateList: some View {
        Group {
            switch host.viewState.content {
            case .loading:
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

            case .failed:
                BLLoadFailureView(
                    message: "orders.general.message.ordersLoadedTry",
                    onRetry: {
                        send(OrderMergeIntent.RetryRequested.shared)
                    },
                    retryIdentifier: BLAccessibilityID.OrderMerge.loadFailureRetryButton
                )
                .accessibilityIdentifier(BLAccessibilityID.OrderMerge.loadFailure)

            case .loaded(let sections):
                if sections.isEmpty {
                    emptyState
                } else {
                    sectionList(sections)
                }
            }
        }
        .blSearchable(text: searchText, prompt: Text("common.action.action.search"))
    }

    /// 沒有可合併或符合搜尋的訂單
    var emptyState: some View {
        LKEmptyState(
            AppLanguage.resolve("orders.merge.label.ordersAvailableMerge", locale: locale),
            systemImage: "tray",
            message: AppLanguage.resolve("orders.merge.message.ordersOnlyMerged", locale: locale)
        )
        .accessibilityIdentifier(BLAccessibilityID.OrderMerge.candidateListEmptyState)
    }

    /// 依日期分組的候選訂單
    ///
    /// - Parameter sections: 依日期由新到舊的區段
    /// - Returns: 候選訂單清單
    func sectionList(_ sections: [OrderMergeSection]) -> some View {
        List {
            ForEach(sections) { section in
                Section {
                    ForEach(section.candidates) {
                        candidateRow($0)
                    }
                } header: {
                    Text(
                        section.title,
                        format: .orderDateSectionTitle(timeZone: timeZone, locale: locale)
                    )
                } footer: {
                    if let notice = section.filterNotice {
                        Text(notice.message)
                            .font(LKFont.footnote)
                            .foregroundStyle(LKColor.textSecondary)
                    }
                }
            }
        }
        .accessibilityIdentifier(BLAccessibilityID.OrderMerge.candidateListRoot)
    }

    /// 顯示候選訂單列，並列出客戶實付
    ///
    /// - Parameter candidate: 該列代表的候選訂單
    /// - Returns: 可點選的候選訂單列
    func candidateRow(_ candidate: OrderMergeCandidate) -> some View {
        Button {
            send(OrderMergeIntent.CandidateTapped(orderId: candidate.id))
        } label: {
            OrderRowView(content: candidate.rowContent, isShowingDate: false)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(BLAccessibilityID.OrderMerge.candidateRow(orderID: candidate.id))
    }

    /// 關閉整個合併流程的工具列按鈕
    var cancelButton: some View {
        Button {
            send(OrderMergeIntent.CancelTapped.shared)
        } label: {
            Image(systemName: "xmark")
        }
        .accessibilityLabel(Text("common.action.cancel"))
        .accessibilityIdentifier(BLAccessibilityID.OrderMerge.cancelButton)
    }

    /// 照片挑選步驟；返回由系統導覽處理，返回動畫期間已經沒有要挑選的照片
    var photoSelectionStep: some View {
        photoPicker
            .navigationTitle(Text("orders.merge.label.keepPhotos"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    continueButton
                }
            }
    }

    /// 要挑選的照片格
    @ViewBuilder
    var photoPicker: some View {
        if let selection = host.viewState.photoSelection {
            MergePhotoPickerSheet(
                selection: selection,
                onToggle: {
                    send(OrderMergeIntent.PhotoToggled(index: Int32($0)))
                }
            ) { photo in
                OrderPhotoView(
                    reference: OrderPhotoReference(
                        savedPhotoHash: photo.sha256,
                        orderID: photo.orderID
                    ),
                    loader: photoLoader
                )
            }
        } else {
            Color.clear
        }
    }

    /// 確認目前保留照片的工具列按鈕
    var continueButton: some View {
        Button("orders.list.button.continue") {
            send(OrderMergeIntent.PhotoSelectionConfirmed.shared)
        }
        .accessibilityIdentifier(BLAccessibilityID.OrderMerge.photoContinueButton)
    }
}

// MARK: - Nested Types

private extension OrderMergeCandidateSheet {

    /// 這個畫面送給共用 Store 的意圖
    typealias OrderMergeIntent = SharedPresentation.ordermerge.OrderMergeIntent

    /// 候選清單之後推入的步驟
    enum PushedStep: Hashable {

        /// 挑選要保留的照片
        case selectPhotos
    }
}

// MARK: - Private Method

private extension OrderMergeCandidateSheet {

    /// 合併流程的導覽路徑，步驟由共用 Store 決定
    var stepPath: Binding<[PushedStep]> {
        Binding {
            host.viewState.photoSelection == nil ? [] : [.selectPhotos]
        } set: { newPath in
            guard newPath.isEmpty, host.viewState.photoSelection != nil else {
                return
            }
            send(OrderMergeIntent.BackToCandidatesTapped.shared)
        }
    }

    /// 搜尋文字的綁定
    var searchText: Binding<String> {
        host.binding(
            { $0.searchText },
            send: { OrderMergeIntent.SearchTextChanged(text: $0) }
        )
    }

    /// 失敗通知的呈現綁定，關閉時告知共用 Store
    var isNoticePresented: Binding<Bool> {
        Binding {
            host.viewState.notice != nil
        } set: { isPresented in
            guard !isPresented, host.viewState.notice != nil else {
                return
            }
            send(OrderMergeIntent.NoticeDismissed.shared)
        }
    }
}

// MARK: - Preview

#if DEBUG

/// 組出預覽用的合併流程
///
/// - Parameter viewState: 預覽顯示的固定內容
/// - Returns: 不讀取照片檔的合併流程
@MainActor private func mergePreview(_ viewState: OrderMergeViewState) -> some View {
    OrderMergeCandidateSheet(
        host: OrderMergeStoreFactory.Handle(fixed: viewState).host,
        send: { _ in },
        photoLoader: .fixed()
    )
}

#Preview("候選選擇") {
    mergePreview(.sample)
}

#Preview("候選訂單載入失敗") {
    mergePreview(.makeSample(content: .failed))
}

#endif
