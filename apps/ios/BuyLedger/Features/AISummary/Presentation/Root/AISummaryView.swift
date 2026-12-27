//
//  AISummaryView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/27.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI
import Textual

/// AI 商品明細總結 sheet
struct AISummaryView: View {

    // MARK: - Properties

    /// 目前使用的動態字級大小
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 畫面顯示的值
    let viewState: AISummaryViewState

    /// 把使用者的操作交給 AI 摘要的共用 Store
    let send: @MainActor (_ intent: any SharedPresentation.aisummary.AiSummaryIntent) -> Void

    // MARK: - Body

    /// 總結 sheet 的內容
    var body: some View {
        NavigationStack {
            sheetContent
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

    /// 揭露與主內容；輔助使用的字級整頁一起捲動，固定在上方的揭露文字才不會被截斷
    @ViewBuilder
    var sheetContent: some View {
        if dynamicTypeSize.isAccessibilitySize {
            ScrollView {
                disclosureAndContent
            }
        } else {
            disclosureAndContent
        }
    }

    /// 由上到下排列的資料傳送揭露與主內容
    var disclosureAndContent: some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing0) {
            dataTransferDisclosure

            content
                .accessibilityElement(children: .contain)
                .accessibilityIdentifier(BLAccessibilityID.AISummary.root)
        }
    }

    /// AI 總結開始前即常駐呈現的第三方雲端資料傳送揭露
    var dataTransferDisclosure: some View {
        LKBanner(AppLanguage.resolve("ai.summary.message.currentListsProduct", locale: locale))
            .accessibilityIdentifier(BLAccessibilityID.AISummary.dataTransferDisclosure)
            .padding(.horizontal, LKSpacing.spacing16)
            .padding(.vertical, LKSpacing.spacing8)
    }

    /// 依目前串流階段呈現的主內容
    @ViewBuilder
    var content: some View {
        switch viewState.phase {
        case .failed(let message, let canRetry):
            ContentUnavailableView {
                Label("ai.summary.label.summaryFailed", systemImage: "exclamationmark.triangle")
            } description: {
                Text(message)
                    .foregroundStyle(LKColor.textSecondary)
            } actions: {
                if canRetry {
                    Button("common.action.button.retry") {
                        send(SharedPresentation.aisummary.AiSummaryIntent.RetryRequested.shared)
                    }
                    .buttonStyle(.borderedProminent)
                    .accessibilityIdentifier(BLAccessibilityID.AISummary.retryButton)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)

        case .streaming, .finished:
            if viewState.summaryText.isEmpty {
                VStack(spacing: LKSpacing.spacing12) {
                    ProgressView()

                    Text("ai.summary.label.aiAnalyzingItem")
                        .font(LKFont.subhead)
                        .foregroundStyle(LKColor.textSecondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else if dynamicTypeSize.isAccessibilitySize {
                // 外層已經整頁捲動
                summary
            } else {
                ScrollView {
                    summary
                }
            }
        }
    }

    /// 摘要文字，以及產生中、截斷與 AI 生成內容的說明
    var summary: some View {
        VStack(alignment: .leading, spacing: LKSpacing.spacing8) {
            StructuredText(markdown: viewState.summaryText)
                .textual.structuredTextStyle(.gitHub)

            if viewState.phase == .streaming {
                HStack(spacing: LKSpacing.spacing4) {
                    ProgressView()
                        .controlSize(.small)

                    Text("ai.summary.label.generating")
                        .font(LKFont.footnote)
                        .foregroundStyle(LKColor.textSecondary)
                }
                .padding(.top, LKSpacing.spacing8)
            }

            if let truncationMessage = viewState.truncationMessage {
                Text(truncationMessage)
                    .padding(.top, LKSpacing.spacing8)
                    .multilineTextAlignment(.leading)
                    .font(LKFont.footnote)
                    .foregroundStyle(LKColor.textSecondary)
            }

            if viewState.isFinished {
                aiDisclaimer
                    .padding(.top, LKSpacing.spacing12)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(LKSpacing.spacing16)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(BLAccessibilityID.AISummary.summary)
    }

    /// 內容生成完成後附在最末的提醒：告知此為 AI 生成內容、可能有誤
    ///
    /// - Note: 整句會換行，不用只適合短標籤的 `LKBadge`
    var aiDisclaimer: some View {
        HStack(spacing: LKSpacing.spacing4) {
            Image(systemName: "sparkles")
                .font(LKFont.labelSm)
                .accessibilityHidden(true)

            Text("ai.summary.message.contentGeneratedAi")
                .multilineTextAlignment(.leading)
                .font(LKFont.caption)
        }
        .padding(.vertical, LKSpacing.spacing8)
        .padding(.horizontal, LKSpacing.spacing12)
        .foregroundStyle(LKColor.textSecondary)
        .background(LKColor.bgSubtle, in: LKShape.lg)
        // `frame` 保持在 `background` 外層，避免背景撐滿整列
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
            phase: .failed(message: "ai.summary.message.summaryFailedTry", canRetry: true)
        ),
        send: { _ in }
    )
}

#Preview("AI 總結不再提供") {
    AISummaryView(
        viewState: AISummaryViewState(
            summaryText: "",
            phase: .failed(message: "ai.summary.message.summariesUnavailable", canRetry: false)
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
