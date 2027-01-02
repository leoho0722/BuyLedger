//
//  CampaignView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/2.
//

import BuyLedgerSharedPresentation
import LeoKit
import SwiftUI

/// 開團分頁的根容器，呈現清單、詳情、表單、確認與通知
///
/// 清單的共用 Store 在分欄外面訂閱，詳情蓋住清單時仍收得到它的輸出
struct CampaignView: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 決定詳情、表單、確認框與通知的 Coordinator
    @Environment(CampaignsCoordinator.self) private var coordinator

    /// App 目前選用的顯示語系
    let language: AppLanguage

    // MARK: - Body

    /// 清單的共用 Store 建立之後才有內容
    var body: some View {
        if let list = coordinator.list {
            SharedStoreContainerView(handle: list) { output in
                coordinator.receive(.list(output))
            } content: { host, _ in
                splitContent(host: host)
            }
            .onAppear {
                coordinator.screenAppeared()
            }
        }
    }
}

// MARK: - Private Views

private extension CampaignView {

    /// 呈現列表與詳情；表單 sheet 與提醒的成功提示掛在容器，確認框與通知只掛在目前最上層的畫面
    ///
    /// - Parameter host: 清單共用 Store 的宿主
    /// - Returns: 分欄畫面
    func splitContent(host: CampaignListStoreFactory.Host) -> some View {
        NavigationSplitView {
            CampaignListView(
                host: host,
                send: coordinator.sendToList,
                language: language,
                selection: coordinator.listSelection
            )
            .campaignAlerts(
                coordinator.path.isEmpty ? coordinator.alertPlan : .empty,
                sendToList: coordinator.sendToList
            )
        } detail: {
            detailContent
        }
        .campaignReminderFeedback(coordinator.reminderFeedback) { feedback in
            coordinator.sendToList(
                SharedPresentation.campaigns.CampaignListIntent.ReminderFeedbackShown(
                    sequence: feedback.sequence
                )
            )
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(BLAccessibilityID.Common.selectedItem(.campaigns))
        .accessibilityValue(Text(verbatim: coordinator.selectedCampaignID ?? ""))
        .sheet(item: presentedSheet) {
            coordinator.sheetDidDismiss()
        } content: { sheet in
            coordinator.view(for: sheet)
        }
    }

    /// 目前所選開團的詳情，未選取時為空狀態
    @ViewBuilder
    var detailContent: some View {
        if let route = coordinator.path.last {
            coordinator.destination(for: route)
                .campaignAlerts(
                    coordinator.alertPlan,
                    sendToList: coordinator.sendToList,
                    sendToDetail: coordinator.sendToDetail
                )
        } else {
            LKEmptyState(
                AppLanguage(locale: locale).resolve("common.navigation.detailEmptyState"),
                systemImage: "shippingbox",
                message: AppLanguage(locale: locale).resolve("common.navigation.selectItemPrompt")
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(LKColor.bgCanvas)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(BLAccessibilityID.Common.detailEmptyState)
        }
    }
}

// MARK: - Private Method

private extension CampaignView {

    /// 表單 sheet 的呈現綁定；往下滑關閉時請表單的共用 Store 關閉，不直接清除
    var presentedSheet: Binding<CampaignsCoordinator.Sheet?> {
        Binding {
            coordinator.sheet
        } set: { sheet in
            guard sheet == nil else {
                return
            }
            coordinator.dismissSheet()
        }
    }
}

// MARK: - Preview

#if DEBUG

#Preview("orders.detail.title.campaigns") {
    @Previewable @State var coordinator = CampaignsCoordinator(
        factories: .previewValue,
        navigate: { _ in }
    )

    CampaignView(language: .traditionalChinese)
        .environment(coordinator)
        .onAppear {
            coordinator.open()
        }
}

#endif
