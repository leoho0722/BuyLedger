//
//  AISummaryView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/27.
//

import BuyLedgerSharedPresentation
import SwiftUI
import Textual

/// AI 商品明細總結 sheet
struct AISummaryView: View {

    // MARK: - Properties

    /// 畫面顯示的值
    let viewState: AISummaryViewState

    /// 把使用者的操作交給 AI 摘要的共用 Store
    let send: @MainActor (_ intent: any SharedPresentation.aisummary.AiSummaryIntent) -> Void

    // MARK: - Body

    /// 總結 sheet 的內容
    var body: some View {
        NavigationStack {
            VStack(alignment: .leading, spacing: 0) {
                dataTransferDisclosure

                content
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier(BLAccessibilityID.AISummary.root)
            }
            .navigationTitle(Text("orders.general.label.aiItemSummary"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                closeToolbarItem
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }
}

// MARK: - Private Views

private extension AISummaryView {

    /// AI 總結開始前即常駐呈現的第三方雲端資料傳送揭露
    @ViewBuilder
    var dataTransferDisclosure: some View {
        Text("ai.summary.message.currentListsProduct")
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal)
            .padding(.vertical, BLSpacing.small)
            .multilineTextAlignment(.leading)
            .blTextStyle(.footnote)
            .foregroundStyle(.blSecondaryLabel)
            .background(.secondary.opacity(0.08))
            .accessibilityIdentifier(BLAccessibilityID.AISummary.dataTransferDisclosure)
    }

    /// 依目前串流階段呈現的主內容
    @ViewBuilder
    var content: some View {
        switch viewState.phase {
        case .failed(let message):
            ContentUnavailableView {
                Label("ai.summary.label.summaryFailed", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
            } actions: {
                Button("common.action.button.retry") {
                    send(SharedPresentation.aisummary.AiSummaryIntent.RetryRequested.shared)
                }
                .buttonStyle(.borderedProminent)
                .accessibilityIdentifier(BLAccessibilityID.AISummary.retryButton)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .streaming, .finished:
            if viewState.summaryText.isEmpty {
                VStack(spacing: BLSpacing.medium) {
                    ProgressView()

                    Text("ai.summary.label.aiAnalyzingItem")
                        .blTextStyle(.subhead)
                        .foregroundStyle(.blSecondaryLabel)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ScrollView {
                    VStack(alignment: .leading, spacing: BLSpacing.small) {
                        StructuredText(markdown: viewState.summaryText)
                            .textual.structuredTextStyle(.gitHub)

                        if viewState.phase == .streaming {
                            HStack(spacing: BLSpacing.extraSmall) {
                                ProgressView()
                                    .controlSize(.small)

                                Text("ai.summary.label.generating")
                                    .blTextStyle(.footnote)
                                    .foregroundStyle(.blSecondaryLabel)
                            }
                            .padding(.top, BLSpacing.small)
                        }

                        if let truncationMessage = viewState.truncationMessage {
                            Text(truncationMessage)
                                .padding(.top, BLSpacing.small)
                                .multilineTextAlignment(.leading)
                                .blTextStyle(.footnote)
                                .foregroundStyle(.blSecondaryLabel)
                        }

                        if viewState.isFinished {
                            aiDisclaimerCapsule
                                .padding(.top, BLSpacing.medium)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding()
                }
            }
        }
    }

    /// 內容生成完成後附在最末的膠囊提醒：告知此為 AI 生成內容、可能有誤
    @ViewBuilder
    var aiDisclaimerCapsule: some View {
        HStack(spacing: BLSpacing.extraSmall) {
            Image(systemName: "sparkles")
                .font(BLTypographyStyle.caption2.font.weight(.semibold))
                .accessibilityHidden(true)

            Text("ai.summary.message.contentGeneratedAi")
                .multilineTextAlignment(.leading)
                .blTextStyle(.caption)
        }
        .padding(.vertical, 7)
        .padding(.horizontal, 14)
        .foregroundStyle(.blSecondaryLabel)
        .background(.secondary.opacity(0.12), in: Capsule())
        // `frame` 保持在 `background` 外層，避免膠囊背景撐滿整列
        .frame(maxWidth: .infinity, alignment: .center)
    }

    /// 總結 sheet 的關閉按鈕
    @ToolbarContentBuilder
    var closeToolbarItem: some ToolbarContent {
        ToolbarItem(placement: .cancellationAction) {
            Button {
                send(SharedPresentation.aisummary.AiSummaryIntent.CloseTapped.shared)
            } label: {
                Image(systemName: "xmark")
            }
            .accessibilityLabel(Text("common.action.label.close"))
            .accessibilityIdentifier(BLAccessibilityID.AISummary.closeButton)
        }
    }
}

// MARK: - Preview

#if DEBUG

#Preview("AI 總結完成") {
    AISummaryView(viewState: .sample, send: { _ in })
}

#endif

#Preview("AI 總結串流中") {
    AISummaryView(
        viewState: AISummaryViewState(
            summaryText: "# 商品摘要\n\nAI 正在產生內容",
            phase: .streaming
        ),
        send: { _ in }
    )
}

#Preview("AI 總結失敗") {
    AISummaryView(
        viewState: AISummaryViewState(
            summaryText: "",
            phase: .failed(message: "ai.summary.message.summaryFailedTry")
        ),
        send: { _ in }
    )
}

#Preview("AI 總結逾時截斷") {
    AISummaryView(
        viewState: AISummaryViewState(
            summaryText: "# 商品摘要\n\n已取得的部分內容",
            phase: .finished(isTruncated: true)
        ),
        send: { _ in }
    )
}
