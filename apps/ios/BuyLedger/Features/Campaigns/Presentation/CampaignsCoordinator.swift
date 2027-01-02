//
//  CampaignsCoordinator.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import Observation
import SwiftUI

/// 開團分頁的 Coordinator：決定目前的詳情與表單
@MainActor
@Observable
final class CampaignsCoordinator {

    // MARK: - Properties

    /// 開團清單的共用 Store；資料不能使用時為 `nil`
    private(set) var list: CampaignListStoreFactory.Handle?

    /// 已推入的詳情，同一時間最多一個
    private(set) var path: [Route] = []

    /// 正在呈現的 sheet，沒有時為 `nil`
    private(set) var sheet: Sheet?

    /// 表單的 sheet 是否還在關閉動畫中
    private(set) var isSheetClosing = false

    /// 詳情的「只看未收款」篩選，換到另一個開團或重新建立 Store 時沿用
    private(set) var isShowingUnpaidOnly = false

    /// 建立共用 Store 的工廠
    private let factories: CampaignsStoreFactories

    /// 前往其他畫面，開團自己的目的地也經過它，再回到這裡
    private let navigate: @MainActor (AppDestination) -> Void

    // MARK: - Init

    /// 建立還沒有共用 Store 的 Coordinator
    ///
    /// - Parameters:
    ///   - factories: 建立共用 Store 的工廠
    ///   - navigate: 前往其他畫面
    init(
        factories: CampaignsStoreFactories,
        navigate: @escaping @MainActor (AppDestination) -> Void
    ) {
        self.factories = factories
        self.navigate = navigate
    }
}

// MARK: - Nested Types

extension CampaignsCoordinator {

    /// 開團分頁可以推入的頁面
    enum Route: Hashable {

        /// 一個開團的詳情
        ///
        /// - Parameters:
        ///   - campaignID: 開團識別值
        ///   - handle: 詳情的共用 Store
        case detail(campaignID: Campaign.ID, handle: CampaignDetailStoreFactory.Handle)
    }

    /// 開團分頁可以彈出的 sheet
    enum Sheet: Identifiable {

        /// 新增或編輯開團的表單
        ///
        /// - Parameter handle: 表單的共用 Store
        case form(handle: CampaignEditFormStoreFactory.Handle)

        /// 識別值，和持有的共用 Store 相同
        var id: ObjectIdentifier {
            switch self {
            case .form(let handle):
                handle.id
            }
        }
    }

    /// 共用 Store 的輸出；詳情與表單帶著識別值，移除之後才處理的要求不會關掉另一個
    enum Event {

        /// 清單的輸出
        ///
        /// - Parameter output: 要處理的輸出
        case list(CampaignListViewOutput)

        /// 詳情的輸出
        ///
        /// - Parameters:
        ///   - output: 要處理的輸出
        ///   - id: 送出輸出的 Store
        case detail(CampaignDetailViewOutput, from: ObjectIdentifier)

        /// 表單的輸出
        ///
        /// - Parameters:
        ///   - output: 要處理的輸出
        ///   - id: 送出輸出的 Store
        case form(CampaignEditFormViewOutput, from: ObjectIdentifier)
    }
}

// MARK: - Computed Properties

extension CampaignsCoordinator {

    /// 所在視窗的識別值，每個視窗各有一個 Coordinator
    ///
    /// 清單、詳情與表單都帶入它，行事曆提醒的結果才會由同一個視窗的清單告知
    var windowID: String {
        String(UInt(bitPattern: ObjectIdentifier(self)))
    }

    /// 目前詳情的開團識別值；沒有開啟詳情時為 `nil`
    var selectedCampaignID: Campaign.ID? {
        switch path.last {
        case .detail(let campaignID, _):
            campaignID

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
                selectedCampaignID
            },
            write: selectCampaign
        )
    }

    /// 表單是否呈現中或正在關閉，確認框與通知都要等它
    var isOccupiedBySheet: Bool {
        sheet != nil || isSheetClosing
    }

    /// 是否有表單、確認框或通知正在呈現，或等表單關閉後呈現
    var isPresentingModal: Bool {
        isOccupiedBySheet || sharedStores.isPresentingModal
    }

    /// 這一刻要呈現的確認框與通知；表單還沒完全離開時為空
    var alertPlan: CampaignAlertPlan {
        guard let list else {
            return .empty
        }
        return CampaignAlertPlan(
            isOccupiedByForm: isOccupiedBySheet,
            list: list.host.viewState,
            detail: detailHandle?.host.viewState
        )
    }

    /// 這一刻要顯示的提醒成功提示；表單還沒完全離開，或有確認框與通知時為 `nil`，等它們關閉後再顯示
    ///
    /// 詳情寫入中也先等：可能正在刪除這個開團，刪除完成時清單會收回提示
    var reminderFeedback: CampaignReminderFeedback? {
        let isDetailWriting = detailHandle?.host.viewState.isWriting ?? false
        guard !isOccupiedBySheet, alertPlan == .empty, !isDetailWriting else {
            return nil
        }
        return list?.host.viewState.reminderFeedback
    }
}

// MARK: - Internal Method

extension CampaignsCoordinator {

    /// 資料可以使用了：建立清單的共用 Store；已經有時不重新建立
    func open() {
        guard list == nil else {
            return
        }
        update { list = factories.campaignList.make(windowID) }
    }

    /// 資料不能使用了：關閉所有共用 Store；「只看未收款」保留
    func close() {
        update {
            path = []
            sheet = nil
            list = nil
        }
        isSheetClosing = false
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

    /// 開啟一個開團的詳情；已經開著同一個時保留原本的詳情
    ///
    /// - Parameter campaignID: 開團識別值
    func showDetail(of campaignID: Campaign.ID) {
        guard list != nil, selectedCampaignID != campaignID else {
            return
        }
        let request = CampaignDetailStoreFactory.Request(
            windowID: windowID,
            campaignID: campaignID,
            isShowingUnpaidOnly: isShowingUnpaidOnly
        )
        push(.detail(campaignID: campaignID, handle: factories.campaignDetail.make(request)))
    }

    /// 開啟開團表單；表單已經開著時不開第二張
    ///
    /// - Parameter campaignID: 要編輯的開團識別值；新增時為 `nil`
    func showForm(for campaignID: Campaign.ID?) {
        guard list != nil, sheet == nil else {
            return
        }
        let request = CampaignEditFormStoreFactory.Request(
            windowID: windowID,
            campaignID: campaignID
        )
        present(.form(handle: factories.campaignEditForm.make(request)))
    }

    /// 彈出 sheet
    ///
    /// - Parameter sheet: 要彈出的 sheet
    func present(_ sheet: Sheet) {
        update { self.sheet = sheet }
    }

    /// 使用者往下滑關閉表單：請表單的共用 Store 關閉，並在同一次操作內處理輸出
    ///
    /// 晚於 sheet 的關閉回呼時，等待中的確認框與通知不會再出現
    func dismissSheet() {
        switch sheet {
        case .form(let handle):
            handle.host.send(
                SharedPresentation.campaigns.CampaignEditFormIntent.CloseRequested.shared
            )
            handle.deliverOutputs { receive(.form($0, from: handle.id)) }

        case nil:
            break
        }
    }

    /// 把操作交給清單的共用 Store；沒有清單時不動作
    ///
    /// - Parameter intent: 使用者的操作
    func sendToList(_ intent: any SharedPresentation.campaigns.CampaignListIntent) {
        guard let list else {
            return
        }
        list.host.send(intent)
        list.deliverOutputs { receive(.list($0)) }
    }

    /// 提醒的成功提示顯示完了，告知清單的共用 Store
    ///
    /// - Parameter sequence: 顯示完的是第幾次提示
    func reminderFeedbackShown(sequence: Int32) {
        sendToList(
            SharedPresentation.campaigns.CampaignListIntent.ReminderFeedbackShown(sequence: sequence)
        )
    }

    /// 把操作交給詳情的共用 Store；沒有開啟詳情時不動作
    ///
    /// - Parameter intent: 使用者的操作
    func sendToDetail(_ intent: any SharedPresentation.campaigns.CampaignDetailIntent) {
        guard let detailHandle else {
            return
        }
        detailHandle.host.send(intent)
        detailHandle.deliverOutputs { receive(.detail($0, from: detailHandle.id)) }
    }

    /// 使用者在清單選取開團，或系統返回清單
    ///
    /// 選取交給清單的共用 Store，由它的輸出開啟詳情
    ///
    /// - Parameter campaignID: 選取的開團識別值；返回清單時為 `nil`
    func selectCampaign(_ campaignID: Campaign.ID?) {
        guard let campaignID else {
            popToRoot()
            return
        }
        sendToList(
            SharedPresentation.campaigns.CampaignListIntent.CampaignSelected(
                campaignId: campaignID
            )
        )
    }

    /// 表單的關閉動畫結束，輪到等待中的確認框或通知
    func sheetDidDismiss() {
        isSheetClosing = false
    }

    /// 開團分頁重新出現；先前離開畫面時 sheet 不會回報關閉動畫結束，在這裡補上
    func screenAppeared() {
        isSheetClosing = false
    }

    /// 開團分頁顯示在畫面上，離開期間有變更時清單重新計算
    func tabSelected() {
        sendToList(
            SharedPresentation.campaigns.CampaignListIntent.TabVisibilityChanged(isVisible: true)
        )
    }

    /// 使用者離開開團分頁：清單在回來之前不重新計算，也不再等表單的關閉動畫
    ///
    /// 離開之後 sheet 不會回報關閉動畫結束，留著會讓其他分頁一直等不到可以顯示通知的時候
    func tabDeselected() {
        isSheetClosing = false
        sendToList(
            SharedPresentation.campaigns.CampaignListIntent.TabVisibilityChanged(isVisible: false)
        )
    }
}

// MARK: - Destinations

extension CampaignsCoordinator {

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
                CampaignDetailView(host: host, send: send)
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
        case .form(let handle):
            SharedStoreContainerView(handle: handle) { output in
                self.receive(.form(output, from: handle.id))
            } content: { host, send in
                CampaignEditView(host: host, send: send)
            }
        }
    }
}

// MARK: - SharedStoreOwner

extension CampaignsCoordinator: SharedStoreOwner {

    /// 開團分頁持有的所有共用 Store，依畫面順序：清單、詳情、表單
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
    /// 開團刪除與改名時，訂單上的名稱已在同一次寫入內更新，不用另外處理
    ///
    /// - Parameter event: 要處理的輸出
    func receive(_ event: Event) {
        switch event {
        case .detail(.navigate(let destination), _), .list(.navigate(let destination)):
            navigate(destination)

        case .detail(.campaignDeleted, _), .form(.campaignRenamed, _), .list(.campaignDeleted):
            break

        case .detail(.closeRequested, let id):
            guard detailHandle?.id == id else {
                return
            }
            popToRoot()

        case .detail(.unpaidOnlyChanged(let isShowingUnpaidOnly), _):
            self.isShowingUnpaidOnly = isShowingUnpaidOnly

        case .form(.closeRequested, let id), .form(.saved, let id):
            closeSheet(id: id)
        }
    }
}

// MARK: - Private Method

private extension CampaignsCoordinator {

    /// 目前詳情的共用 Store；沒有開啟詳情時為 `nil`
    var detailHandle: CampaignDetailStoreFactory.Handle? {
        switch path.last {
        case .detail(_, let handle):
            handle

        case nil:
            nil
        }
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

    /// 表單持有的共用 Store
    ///
    /// - Parameter sheet: 正在呈現的 sheet
    /// - Returns: 把輸出轉成事件的項目
    func entry(of sheet: Sheet) -> SharedStoreEntry<Event> {
        switch sheet {
        case .form(let handle):
            let id = handle.id
            return SharedStoreEntry(handle) { .form($0, from: id) }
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
}
