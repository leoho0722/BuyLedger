//
//  OrdersCoordinator.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Observation
import SwiftUI

/// 訂單分頁的 Coordinator：決定目前的詳情、sheet，以及確認框與通知何時顯示
///
/// 同一時間只呈現一項：前一張 sheet 的關閉動畫結束之後，才輪到等待中的 sheet、確認框或通知
@MainActor
@Observable
final class OrdersCoordinator {

    // MARK: - Properties

    /// 訂單清單的共用 Store；資料不能使用時為 `nil`
    private(set) var list: OrderListStoreFactory.Handle?

    /// 已推入的詳情，同一時間最多一個
    private(set) var path: [Route] = []

    /// 正在呈現的 sheet，沒有時為 `nil`
    private(set) var sheet: Sheet?

    /// 詳情關閉後才能告知使用者的事，沒有時為 `nil`
    private(set) var closedDetailNotice: OrderDetailNotice?

    /// 前一張 sheet 是否還在關閉動畫中
    private(set) var isSheetClosing = false

    /// 清單的篩選面板或類別選擇器是否還在關閉動畫中
    private(set) var isListSheetClosing = false

    /// 等前一張 sheet 關閉後才呈現的 sheet；同一時間最多一個，後來的取代先來的
    private(set) var queuedRequest: SheetRequest?

    /// 篩選改變後，等待收合詳情的工作
    @ObservationIgnored
    private(set) var pendingCollapse: Task<Void, Never>?

    /// 刪除不會存檔的照片暫存檔的工作
    @ObservationIgnored
    private(set) var pendingPhotoDiscard: Task<Void, Never>?

    /// 訂單分頁是否在畫面上
    @ObservationIgnored
    private var isTabSelected = true

    /// 建立共用 Store 的工廠
    private let factories: OrdersStoreFactories

    /// 匯入照片與刪除暫存檔
    private let photoService: PhotoService

    /// 讀取並核對訂單的照片
    private let photoLoader: OrderPhotoLoader

    /// 前往其他畫面，訂單自己的目的地也經過它，再回到這裡
    private let navigate: @MainActor (AppDestination) -> Void

    // MARK: - Init

    /// 建立還沒有共用 Store 的 Coordinator
    ///
    /// - Parameters:
    ///   - factories: 建立共用 Store 的工廠
    ///   - photoService: 匯入照片與刪除暫存檔
    ///   - photoLoader: 讀取並核對訂單的照片
    ///   - navigate: 前往其他畫面
    init(
        factories: OrdersStoreFactories,
        photoService: PhotoService,
        photoLoader: OrderPhotoLoader,
        navigate: @escaping @MainActor (AppDestination) -> Void
    ) {
        self.factories = factories
        self.photoService = photoService
        self.photoLoader = photoLoader
        self.navigate = navigate
    }
}

// MARK: - Nested Types

extension OrdersCoordinator {

    /// 訂單分頁可以推入的頁面
    enum Route: Hashable {

        /// 一筆訂單的詳情
        ///
        /// - Parameters:
        ///   - orderID: 訂單編號
        ///   - handle: 詳情的共用 Store
        case detail(orderID: LedgerOrder.ID, handle: OrderDetailStoreFactory.Handle)
    }

    /// 訂單分頁可以彈出的 sheet
    enum Sheet: Identifiable {

        /// 新增、編輯訂單或確認合併的表單
        ///
        /// - Parameters:
        ///   - seed: 開啟表單的方式
        ///   - handle: 表單的共用 Store
        case edit(seed: OrderFormSeed, handle: OrderEditStoreFactory.Handle)

        /// 合併候選與照片挑選
        ///
        /// - Parameters:
        ///   - primaryID: 主訂單編號
        ///   - handle: 合併流程的共用 Store
        case merge(primaryID: LedgerOrder.ID, handle: OrderMergeStoreFactory.Handle)

        /// AI 商品明細摘要
        ///
        /// - Parameter handle: AI 摘要的共用 Store
        case aiSummary(handle: AISummaryStoreFactory.Handle)

        /// 識別值，和持有的共用 Store 相同
        var id: ObjectIdentifier {
            switch self {
            case .edit(_, let handle):
                handle.id

            case .merge(_, let handle):
                handle.id

            case .aiSummary(let handle):
                handle.id
            }
        }
    }

    /// 要呈現的 sheet；輪到它時才建立共用 Store
    enum SheetRequest: Equatable, Sendable {

        /// 訂單表單
        ///
        /// - Parameter seed: 開啟表單的方式
        case edit(OrderFormSeed)

        /// 合併候選
        ///
        /// - Parameter primaryID: 主訂單編號
        case merge(primaryID: LedgerOrder.ID)

        /// AI 商品明細摘要
        ///
        /// - Parameter request: 交給模型的內容、供應商與模型
        case aiSummary(AISummaryStoreFactory.Request)
    }

    /// 共用 Store 的輸出；詳情與 sheet 帶著識別值，移除之後才處理的要求不會關掉另一個
    enum Event {

        /// 清單的輸出
        ///
        /// - Parameter output: 要處理的輸出
        case list(OrderListViewOutput)

        /// 詳情的輸出
        ///
        /// - Parameters:
        ///   - output: 要處理的輸出
        ///   - id: 送出輸出的 Store
        case detail(OrderDetailViewOutput, from: ObjectIdentifier)

        /// 表單的輸出
        ///
        /// - Parameters:
        ///   - output: 要處理的輸出
        ///   - id: 送出輸出的 Store
        case edit(OrderEditViewOutput, from: ObjectIdentifier)

        /// 合併流程的輸出
        ///
        /// - Parameters:
        ///   - output: 要處理的輸出
        ///   - id: 送出輸出的 Store
        case merge(OrderMergeViewOutput, from: ObjectIdentifier)

        /// AI 摘要的輸出
        ///
        /// - Parameters:
        ///   - output: 要處理的輸出
        ///   - id: 送出輸出的 Store
        case aiSummary(AISummaryViewOutput, from: ObjectIdentifier)
    }
}

private extension OrdersCoordinator {

    /// 清單的共用 Store 收到的意圖
    typealias OrderListIntent = SharedPresentation.orderlist.OrderListIntent
}

// MARK: - Computed Properties

extension OrdersCoordinator {

    /// 目前詳情的訂單編號；沒有開啟詳情時為 `nil`
    var selectedOrderID: LedgerOrder.ID? {
        switch path.last {
        case .detail(let orderID, _):
            orderID

        case nil:
            nil
        }
    }

    /// 清單的原生選取，寫入時開啟或關閉詳情
    ///
    /// 兩個動作都只擷取 Coordinator：多擷取其他值時，每次建立的都不相等，清單會多重算
    var listSelection: ListSelection {
        ListSelection(
            read: { [self] in
                selectedOrderID
            },
            write: selectOrder
        )
    }

    /// 是否有 sheet、確認框或通知正在呈現，或等前一項關閉後呈現
    var isPresentingModal: Bool {
        isOccupiedBySheet || closedDetailNotice != nil || sharedStores.isPresentingModal
    }

    /// 這一刻要呈現的確認框與通知；sheet 還沒完全離開時為空
    var alertPlan: OrdersAlertPlan {
        guard let list else {
            return .empty
        }
        return OrdersAlertPlan(
            isOccupiedBySheet: isOccupiedBySheet,
            list: list.host.viewState,
            detail: detailHandle?.host.viewState,
            closedDetailNotice: closedDetailNotice
        )
    }
}

// MARK: - Internal Method

extension OrdersCoordinator {

    /// 資料可以使用了：建立清單的共用 Store；已經有時不重新建立
    func open() {
        guard list == nil else {
            return
        }
        update { list = factories.orderList.make() }
    }

    /// 資料不能使用了：關閉所有共用 Store，並放棄等待中的呈現
    func close() {
        pendingCollapse?.cancel()
        pendingCollapse = nil
        queuedRequest = nil
        update {
            list = nil
            path = []
            sheet = nil
        }
        // 處理關閉前的輸出時可能又留下等待中的呈現，所以最後才清除
        queuedRequest = nil
        closedDetailNotice = nil
        isSheetClosing = false
        isListSheetClosing = false
    }

    /// 推入頁面，取代目前的詳情
    ///
    /// - Parameter route: 要前往的頁面
    func push(_ route: Route) {
        update { path = [route] }
    }

    /// 回到清單；已在清單時不動作
    func popToRoot() {
        guard !path.isEmpty else {
            return
        }
        update { path = [] }
    }

    /// 使用者在清單選取訂單，或系統返回清單
    ///
    /// - Parameter orderID: 選取的訂單編號；返回清單時為 `nil`
    func selectOrder(_ orderID: LedgerOrder.ID?) {
        guard let orderID else {
            popToRoot()
            return
        }
        showDetail(of: orderID)
    }

    /// 開啟一筆訂單的詳情；已經開著同一筆時保留原本的詳情
    ///
    /// - Parameter orderID: 訂單編號
    func showDetail(of orderID: LedgerOrder.ID) {
        guard list != nil, selectedOrderID != orderID else {
            return
        }
        push(.detail(orderID: orderID, handle: factories.orderDetail.make(orderID)))
    }

    /// 只列出一位客戶的訂單
    ///
    /// - Parameter customerName: 客戶姓名
    func showOrders(ofCustomer customerName: String) {
        showOnly(OrderListIntent.CustomerOrdersRequested(customerName: customerName))
    }

    /// 只列出一個商品類別的訂單
    ///
    /// - Parameter categoryName: 商品類別名稱
    func showOrders(ofCategory categoryName: String) {
        showOnly(OrderListIntent.CategoryOrdersRequested(categoryName: categoryName))
    }

    /// 呈現 sheet；前一張還在關閉時等它結束，已經有 sheet 時不開第二張
    ///
    /// - Parameter request: 要呈現的 sheet
    func present(_ request: SheetRequest) {
        guard list != nil, sheet == nil, !isListSheetOpen else {
            return
        }
        queuedRequest = request
        presentQueuedRequest()
    }

    /// 使用者往下滑關閉 sheet：請它的共用 Store 關閉，並在同一次操作內處理輸出
    ///
    /// 直接移除會漏掉 Store 關閉時要做的事，例如刪除不會存檔的照片
    func dismissSheet() {
        switch sheet {
        case .edit(_, let handle):
            handle.host.send(SharedPresentation.orderedit.OrderEditIntent.CancelTapped.shared)
            handle.deliverOutputs { receive(.edit($0, from: handle.id)) }

        case .merge(_, let handle):
            handle.host.send(SharedPresentation.ordermerge.OrderMergeIntent.CancelTapped.shared)
            handle.deliverOutputs { receive(.merge($0, from: handle.id)) }

        case .aiSummary(let handle):
            handle.host.send(SharedPresentation.aisummary.AiSummaryIntent.CloseTapped.shared)
            handle.deliverOutputs { receive(.aiSummary($0, from: handle.id)) }

        case nil:
            break
        }
    }

    /// sheet 的關閉動畫結束，輪到等待中的 sheet、確認框或通知
    func sheetDidDismiss() {
        isSheetClosing = false
        presentQueuedRequest()
    }

    /// 把操作交給清單的共用 Store，並記下篩選面板或類別選擇器是不是因此開始關閉
    ///
    /// - Parameter intent: 使用者的操作
    func sendToList(_ intent: any SharedPresentation.orderlist.OrderListIntent) {
        guard let list else {
            return
        }
        let wasListSheetOpen = isListSheetOpen
        list.host.send(intent)
        if wasListSheetOpen, !isListSheetOpen {
            isListSheetClosing = true
        }
        list.deliverOutputs { receive(.list($0)) }
    }

    /// 把操作交給詳情的共用 Store；沒有開啟詳情時不動作
    ///
    /// - Parameter intent: 使用者的操作
    func sendToDetail(_ intent: any SharedPresentation.orderdetail.OrderDetailIntent) {
        guard let detailHandle else {
            return
        }
        detailHandle.host.send(intent)
        detailHandle.deliverOutputs { receive(.detail($0, from: detailHandle.id)) }
    }

    /// 清單的篩選面板或類別選擇器的關閉動畫結束，輪到等待中的 sheet、確認框或通知
    func listSheetDidDismiss() {
        isListSheetClosing = false
        presentQueuedRequest()
    }

    /// 關閉詳情離開後才顯示的通知
    func dismissClosedDetailNotice() {
        closedDetailNotice = nil
    }

    /// 訂單分頁重新出現；先前離開畫面時 sheet 不會回報關閉動畫結束，在這裡補上
    func screenAppeared() {
        isSheetClosing = false
        isListSheetClosing = false
        presentQueuedRequest()
    }

    /// 訂單分頁顯示在畫面上，離開期間有變更時清單重新整理
    func tabSelected() {
        sendToList(OrderListIntent.TabVisibilityChanged(isVisible: true))
        // 離開期間留下的輸出先交出，那時要求的 AI 摘要已經過時
        isTabSelected = true
    }

    /// 使用者離開訂單分頁：清單在回來之前不重新整理，放棄還沒呈現的 sheet，也不再等關閉動畫
    ///
    /// 離開之後 sheet 不會回報關閉動畫結束，留著會讓其他分頁一直等不到可以顯示通知的時候
    func tabDeselected() {
        isTabSelected = false
        sendToList(OrderListIntent.TabVisibilityChanged(isVisible: false))
        // 處理離開前的輸出時可能又留下等待中的呈現，所以最後才清除
        queuedRequest = nil
        isSheetClosing = false
        isListSheetClosing = false
    }
}

// MARK: - Destinations

extension OrdersCoordinator {

    /// 產生頁面要顯示的畫面
    ///
    /// - Parameter route: 要顯示的頁面
    /// - Returns: 該頁面的畫面
    @ViewBuilder
    func destination(for route: Route) -> some View {
        switch route {
        case .detail(_, let handle):
            SharedStoreContainerView(handle: handle) { output in
                self.receive(.detail(output, from: handle.id))
            } content: { host, send in
                OrderDetailView(viewState: host.viewState, send: send)
            }
        }
    }

    /// 產生 sheet 要顯示的畫面
    ///
    /// - Parameter sheet: 要顯示的 sheet
    /// - Returns: 該 sheet 的畫面
    @ViewBuilder
    func view(for sheet: Sheet) -> some View {
        switch sheet {
        case .edit(_, let handle):
            SharedStoreContainerView(handle: handle) { output in
                self.receive(.edit(output, from: handle.id))
            } content: { host, send in
                OrderEditView(
                    host: host,
                    send: send,
                    photoService: self.photoService,
                    photoLoader: self.photoLoader
                )
            }

        case .merge(_, let handle):
            SharedStoreContainerView(handle: handle) { output in
                self.receive(.merge(output, from: handle.id))
            } content: { host, send in
                OrderMergeCandidateSheet(host: host, send: send, photoLoader: self.photoLoader)
            }

        case .aiSummary(let handle):
            SharedStoreContainerView(handle: handle) { output in
                self.receive(.aiSummary(output, from: handle.id))
            } content: { host, send in
                AISummaryView(viewState: host.viewState, send: send)
            }
        }
    }
}

// MARK: - SharedStoreOwner

extension OrdersCoordinator: SharedStoreOwner {

    /// 訂單分頁持有的所有共用 Store，依畫面順序：清單、詳情、sheet
    var sharedStores: SharedStoreList<Event> {
        var entries: [SharedStoreEntry<Event>] = []
        if let list {
            entries.append(SharedStoreEntry(list) { .list($0) })
        }
        entries += path.map { entry(of: $0) }
        if let sheet {
            entries.append(entry(of: sheet))
        }
        return SharedStoreList(entries)
    }

    /// 處理共用 Store 的輸出，所有輸出只在這裡解讀
    ///
    /// - Parameter event: 要處理的輸出
    func receive(_ event: Event) {
        switch event {
        case .list(let output):
            receiveFromList(output)

        case .detail(let output, let id):
            receiveFromDetail(output, id: id)

        case .edit(let output, let id):
            receiveFromEdit(output, id: id)

        case .merge(.completed(let seed), let id):
            guard sheet?.id == id else {
                // 使用者已經離開合併流程，不再開啟確認表單
                return
            }
            // 候選與確認表單是兩張 sheet，前一張的關閉動畫結束後才呈現
            queuedRequest = .edit(seed)
            closeSheet(id: id)

        case .merge(.closeRequested, let id):
            closeSheet(id: id)

        case .aiSummary(.closeRequested, let id):
            closeSheet(id: id)
        }
    }
}

// MARK: - Private Method

private extension OrdersCoordinator {

    /// 目前詳情的共用 Store；沒有開啟詳情時為 `nil`
    var detailHandle: OrderDetailStoreFactory.Handle? {
        switch path.last {
        case .detail(_, let handle):
            handle

        case nil:
            nil
        }
    }

    /// 清單的篩選面板或類別選擇器是否開著
    var isListSheetOpen: Bool {
        guard let viewState = list?.host.viewState else {
            return false
        }
        return viewState.filterSheet != nil || viewState.categoryPicker != nil
    }

    /// 是否有 sheet 呈現中、關閉中或等待呈現
    var isOccupiedBySheet: Bool {
        sheet != nil || queuedRequest != nil || isSheetClosing || isListSheetClosing
            || isListSheetOpen
    }

    /// 詳情持有的共用 Store
    ///
    /// - Parameter route: 已推入的頁面
    /// - Returns: 把輸出轉成事件的項目
    func entry(of route: Route) -> SharedStoreEntry<Event> {
        switch route {
        case .detail(_, let handle):
            let id = handle.id
            return SharedStoreEntry(handle) { .detail($0, from: id) }
        }
    }

    /// sheet 持有的共用 Store
    ///
    /// - Parameter sheet: 正在呈現的 sheet
    /// - Returns: 把輸出轉成事件的項目
    func entry(of sheet: Sheet) -> SharedStoreEntry<Event> {
        let id = sheet.id
        switch sheet {
        case .edit(_, let handle):
            return SharedStoreEntry(handle) { .edit($0, from: id) }

        case .merge(_, let handle):
            return SharedStoreEntry(handle) { .merge($0, from: id) }

        case .aiSummary(let handle):
            return SharedStoreEntry(handle) { .aiSummary($0, from: id) }
        }
    }

    /// 處理清單的輸出
    ///
    /// - Parameter output: 要處理的輸出
    func receiveFromList(_ output: OrderListViewOutput) {
        switch output {
        case .navigate(let destination):
            navigate(destination)

        case .aiSummaryRequested(let prompt, let providerID, let chosenModel):
            guard isTabSelected, alertPlan == .empty else {
                // 讀取偏好的期間離開了分頁，或又出現確認框或通知，不蓋過它
                return
            }
            present(
                .aiSummary(
                    AISummaryStoreFactory.Request(
                        prompt: prompt,
                        providerID: providerID,
                        chosenModel: chosenModel
                    )
                )
            )

        case .filtersChanged:
            scheduleCollapse()

        case .datePeriodExcluded(let orderIDs):
            guard let selectedOrderID, orderIDs.contains(selectedOrderID) else {
                return
            }
            popToRoot()

        case .orderRemoved(let orderID):
            closeScreens(of: orderID)
        }
    }

    /// 處理詳情的輸出
    ///
    /// - Parameters:
    ///   - output: 要處理的輸出
    ///   - id: 送出輸出的 Store
    func receiveFromDetail(_ output: OrderDetailViewOutput, id: ObjectIdentifier) {
        switch output {
        case .navigate(let destination):
            navigate(destination)

        case .noticeRaised(let notice):
            guard closedDetailNotice == nil else {
                // 前一則還沒看到，不換掉它
                return
            }
            closedDetailNotice = notice

        case .closeRequested:
            guard detailHandle?.id == id else {
                return
            }
            popToRoot()
        }
    }

    /// 處理表單的輸出；新增、儲存與合併都不會自動開啟詳情
    ///
    /// - Parameters:
    ///   - output: 要處理的輸出
    ///   - id: 送出輸出的 Store
    func receiveFromEdit(_ output: OrderEditViewOutput, id: ObjectIdentifier) {
        switch output {
        case .closed, .orderCreated, .orderUpdated:
            closeSheet(id: id)

        case .ordersMerged(let orderID, let sourceIDs):
            closeSheet(id: id)
            guard let selectedOrderID, selectedOrderID != orderID,
                  sourceIDs.contains(selectedOrderID) else {
                return
            }
            popToRoot()

        case .stagedPhotosDiscarded(let paths):
            let photoService = self.photoService
            let previous = pendingPhotoDiscard
            pendingPhotoDiscard = Task {
                await previous?.value
                await photoService.discardStagedPhotos(paths)
            }
        }
    }

    /// 從其他分頁前往時只列出符合的訂單，並立刻收合不在結果裡的詳情；清單還沒整理好時等整理好再收合
    ///
    /// - Parameter intent: 指定客戶或類別的意圖
    func showOnly(_ intent: any SharedPresentation.orderlist.OrderListIntent) {
        sendToList(intent)
        pendingCollapse?.cancel()
        pendingCollapse = nil
        collapseExcludedDetail()
    }

    /// 篩選改變後延後一個動作才收合詳情，讓清單先完成這次更新；到期時再檢查一次
    func scheduleCollapse() {
        pendingCollapse?.cancel()
        pendingCollapse = Task { [weak self] in
            guard !Task.isCancelled else {
                return
            }
            self?.collapseExcludedDetail()
        }
    }

    /// 詳情的訂單不在目前的清單時回到清單
    ///
    /// 清單還沒依最新的訂單整理好時不判斷；整理好之後清單會再送出篩選改變的輸出
    func collapseExcludedDetail() {
        guard let selectedOrderID, let list, !list.host.viewState.isFilterResultPending,
              !list.host.viewState.containsOrder(id: selectedOrderID) else {
            return
        }
        popToRoot()
    }

    /// 訂單已經不存在：關閉它的詳情與正在編輯它的表單，其他訂單的畫面不動
    ///
    /// - Parameter orderID: 不存在的訂單編號
    func closeScreens(of orderID: LedgerOrder.ID) {
        if selectedOrderID == orderID {
            popToRoot()
        }
        if case .edit(let seed, let handle) = sheet, seed.editedOrderID == orderID {
            closeSheet(id: handle.id)
        }
    }

    /// 移除指定的 sheet；已經換成另一張時不動
    ///
    /// - Parameter id: 要移除的 sheet 識別值
    func closeSheet(id: ObjectIdentifier) {
        guard sheet?.id == id else {
            return
        }
        isSheetClosing = true
        update { sheet = nil }
    }

    /// 沒有其他 sheet 還在畫面上時，呈現等待中的那一張
    func presentQueuedRequest() {
        guard let request = queuedRequest, list != nil, sheet == nil,
              !isSheetClosing, !isListSheetClosing, !isListSheetOpen else {
            return
        }
        queuedRequest = nil
        update { sheet = makeSheet(for: request) }
    }

    /// 建立要呈現的 sheet 與它的共用 Store
    ///
    /// - Parameter request: 要呈現的 sheet
    /// - Returns: 持有新的共用 Store 的 sheet
    func makeSheet(for request: SheetRequest) -> Sheet {
        switch request {
        case .edit(let seed):
            .edit(seed: seed, handle: factories.orderEdit.make(seed.shared))

        case .merge(let primaryID):
            .merge(primaryID: primaryID, handle: factories.orderMerge.make(primaryID))

        case .aiSummary(let request):
            .aiSummary(handle: factories.aiSummary.make(request))
        }
    }
}
