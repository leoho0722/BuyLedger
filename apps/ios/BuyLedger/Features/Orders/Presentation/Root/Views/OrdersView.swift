//
//  OrdersView.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/1.
//

import SwiftUI

/// 訂單功能的自適應清單與詳情分欄宿主
///
/// 清單的共用 Store 在分欄外面訂閱，詳情蓋住清單時仍收得到它的輸出
struct OrdersView: View {

    // MARK: - Properties

    /// 訂單宿主可用的水平尺寸分類
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass

    /// 決定詳情、sheet、確認框與通知的 Coordinator
    @Environment(OrdersCoordinator.self) private var coordinator

    /// App 目前選用的顯示語系
    let language: AppLanguage

    // MARK: - Body

    /// 清單的共用 Store 建立之後才有內容
    var body: some View {
        if let list = coordinator.list {
            SharedStoreContainerView(handle: list) { output in
                coordinator.receive(.list(output))
            } content: { host, _ in
                // 清單的操作都經過 Coordinator，篩選面板關閉時它才知道要等關閉動畫
                splitContent(host: host)
            }
            .onAppear {
                coordinator.screenAppeared()
            }
        }
    }
}

// MARK: - Private Views

private extension OrdersView {

    /// 以唯一詳情路徑承載的分欄；所有 sheet 掛在這一層，版面在窄版與寬版之間切換時不會關閉
    ///
    /// 這裡不讀取清單的畫面值，否則每次按鍵都會重算整個分欄
    ///
    /// - Parameter host: 清單共用 Store 的宿主
    /// - Returns: 分欄畫面
    func splitContent(host: OrderListStoreFactory.Host) -> some View {
        NavigationSplitView {
            listContent(host: host)
                .ordersAlerts(isDetail: false)
        } detail: {
            OrdersDetailColumn()
                .ordersAlerts(isDetail: true)
        }
        .sheet(item: presentedSheet) {
            coordinator.sheetDidDismiss()
        } content: { sheet in
            coordinator.view(for: sheet)
        }
        .orderListSheets(host: host, send: coordinator.sendToList) {
            coordinator.listSheetDidDismiss()
        }
    }

    /// 清單欄內容，依訂單分頁自身的水平尺寸分類決定並排或單欄
    ///
    /// - Parameter host: 清單共用 Store 的宿主
    /// - Returns: 寬版或窄版的清單
    @ViewBuilder
    func listContent(host: OrderListStoreFactory.Host) -> some View {
        if horizontalSizeClass == .regular {
            OrdersRegularListContent(
                selection: coordinator.listSelection,
                host: host,
                send: coordinator.sendToList,
                language: language
            )
        } else {
            OrdersCompactView(
                selection: coordinator.listSelection,
                host: host,
                send: coordinator.sendToList,
                language: language
            )
        }
    }
}

// MARK: - Private Method

private extension OrdersView {

    /// sheet 的呈現綁定；往下滑關閉時請它的共用 Store 關閉，不直接清除
    var presentedSheet: Binding<OrdersCoordinator.Sheet?> {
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

#Preview("訂單瀏覽") {
    @Previewable @State var coordinator = OrdersCoordinator(
        factories: .previewValue,
        photoService: .previewValue,
        photoLoader: OrderPhotoLoader(photosByHash: [:]),
        navigate: { _ in }
    )

    OrdersView(language: .traditionalChinese)
        .environment(coordinator)
        .environment(\.horizontalSizeClass, .regular)
        .onAppear {
            coordinator.open()
        }
}

#endif
