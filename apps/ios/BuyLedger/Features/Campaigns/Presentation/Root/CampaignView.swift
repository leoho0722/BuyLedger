//
//  CampaignView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/10/2.
//

import BuyLedgerSharedPresentation
import ComposableArchitecture
import LeoKit
import SwiftUI

/// 開團分頁的根容器，統一管理詳情導覽、表單、確認與通知
///
/// 清單的共用 Store 在分欄外面訂閱，詳情蓋住清單時仍收得到它的輸出
struct CampaignView: View {

    // MARK: - Properties

    /// App 根層依語言偏好注入的 `locale`
    @Environment(\.locale) private var locale

    /// 畫面的狀態與事件來源，由父層建立後傳入
    let store: StoreOf<CampaignFeature>

    /// App 目前選用的顯示語系
    let language: AppLanguage

    // MARK: - Body

    /// 清單的共用 Store 建立之後才有內容；Store 在關卡變成 `ready` 時由根功能建立
    var body: some View {
        if let listStore = store.scope(\.list, action: \.list) {
            SharedStoreElementView(store: listStore) { host, send in
                splitContent(listHost: host, sendToList: send)
            }
        }
    }
}

// MARK: - Private Views

private extension CampaignView {

    /// 呈現列表與詳情；表單 sheet 掛在容器，確認框與通知只掛在目前最上層的畫面
    ///
    /// - Parameters:
    ///   - listHost: 清單共用 Store 的宿主
    ///   - sendToList: 把意圖交給清單的共用 Store
    /// - Returns: 分欄畫面
    func splitContent(
        listHost: CampaignStoreFactory.Host,
        sendToList: @escaping SendToList
    ) -> some View {
        NavigationSplitView {
            CampaignListView(
                host: listHost,
                send: sendToList,
                language: language,
                selection: selection(sendToList: sendToList)
            )
            .campaignAlerts(
                store.path.isEmpty ? alertPlan(list: listHost.viewState, detail: nil) : .empty,
                sendToList: sendToList
            )
        } detail: {
            detailContent(listHost: listHost, sendToList: sendToList)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(BLAccessibilityID.Common.selectedItem(.campaigns))
        .accessibilityValue(Text(verbatim: store.detailCampaignID ?? ""))
        .sheet(item: presentedForm) {
            // 表單 sheet 關閉動畫結束後，輪到等待中的確認框或通知
            store.send(.view(.formSheetDismissed))
        } content: { formStore in
            SharedStoreElementView(store: formStore) { host, send in
                CampaignEditView(host: host, send: send)
            }
        }
    }

    /// 目前所選開團的詳情，未選取時為空狀態
    ///
    /// - Parameters:
    ///   - listHost: 清單共用 Store 的宿主，清單的確認框與通知也呈現在詳情上
    ///   - sendToList: 把意圖交給清單的共用 Store
    /// - Returns: 詳情或空狀態
    @ViewBuilder
    func detailContent(
        listHost: CampaignStoreFactory.Host,
        sendToList: @escaping SendToList
    ) -> some View {
        if let detailStore {
            SharedStoreElementView(store: detailStore) { host, send in
                CampaignDetailView(host: host, send: send)
                    .campaignAlerts(
                        alertPlan(list: listHost.viewState, detail: host.viewState),
                        sendToList: sendToList,
                        sendToDetail: send
                    )
            }
        } else {
            LKEmptyState(
                AppLanguage.resolve("common.navigation.detailEmptyState", locale: locale),
                systemImage: "shippingbox",
                message: AppLanguage.resolve("common.navigation.selectItemPrompt", locale: locale)
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(LKColor.bgCanvas)
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier(BLAccessibilityID.Common.detailEmptyState)
        }
    }
}

// MARK: - Nested Types

private extension CampaignView {

    /// 把意圖交給清單的共用 Store
    typealias SendToList = @MainActor (
        _ intent: any SharedPresentation.campaigns.CampaignListIntent
    ) -> Void
}

// MARK: - Private Method

private extension CampaignView {

    /// 目前所選開團項目的詳情子 `Store`
    var detailStore: StoreOf<CampaignFeature.DetailElement>? {
        guard let pathID = store.path.ids.last else {
            return nil
        }
        return store.scope(\.path[id: pathID, case: \.detail], action: \.path[id: pathID].detail)
    }

    /// 表單 sheet 的呈現綁定；下滑關閉時請表單的共用 Store 關閉，不直接清除狀態
    ///
    /// 關閉要在這次操作內完成：晚於 sheet 的關閉回呼時，等待中的確認框與通知不會再出現
    var presentedForm: Binding<StoreOf<CampaignPresentationFeature.FormElement>?> {
        Binding {
            store.scope(\.presentation.form, action: \.presentation.form)
        } set: { formStore in
            guard formStore == nil, let handle = store.presentation.form?.handle else {
                return
            }
            handle.host.send(
                SharedPresentation.campaigns.CampaignEditFormIntent.CloseRequested.shared
            )
            handle.deliverOutputs { output in
                store.send(.view(.formOutputReceived(output)))
            }
        }
    }

    /// 清單選取與導覽路徑的雙向綁定；`nil` 代表系統已返回開團清單
    ///
    /// - Parameter sendToList: 把意圖交給清單的共用 Store
    /// - Returns: 目前詳情的開團識別值綁定
    func selection(sendToList: @escaping SendToList) -> Binding<Campaign.ID?> {
        Binding {
            store.detailCampaignID
        } set: { campaignID in
            guard let campaignID else {
                store.send(.view(.detailClosed))
                return
            }
            sendToList(
                SharedPresentation.campaigns.CampaignListIntent.CampaignSelected(
                    campaignId: campaignID
                )
            )
        }
    }

    /// 這一刻要呈現的確認框與通知
    ///
    /// - Parameters:
    ///   - list: 清單的畫面值
    ///   - detail: 詳情的畫面值；沒有開啟詳情時為 `nil`
    /// - Returns: 只掛在最上層畫面的內容
    func alertPlan(
        list: CampaignListViewState,
        detail: CampaignDetailViewState?
    ) -> CampaignAlertPlan {
        CampaignAlertPlan(
            isOccupiedByForm: store.presentation.isOccupiedByForm,
            list: list,
            detail: detail
        )
    }
}

// MARK: - Preview

#if DEBUG

#Preview("orders.detail.title.campaigns") {
    let previewState: CampaignFeature.State = {
        var state = CampaignFeature.State()
        // 這個 Preview 沒有根功能，不會建立清單的 Store
        state.list = CampaignFeature.ListElement.State(
            handle: CampaignStoreFactory.Handle(fixed: .sample)
        )
        return state
    }()

    CampaignView(
        store: Store(initialState: previewState) {
            CampaignFeature()
        },
        language: .traditionalChinese
    )
}

#endif
