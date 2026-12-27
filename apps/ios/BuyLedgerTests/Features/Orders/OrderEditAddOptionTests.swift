//
//  OrderEditAddOptionTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/27.
//

import BuyLedgerShared
import BuyLedgerSharedPresentation
import Foundation
import SwiftUI
import Testing

@testable import BuyLedger

/// 在訂單表單新增主檔選項的單元測試，由真的共用 Store 走新增選項頁的每一步，涵蓋成功、失敗與寫入中返回
///
/// - Note: 狀態沒有出現時以時間上限讓測試失敗
@MainActor
@Suite(.timeLimit(.hangLimit))
struct OrderEditAddOptionTests {

    // spectra-scenario: order-reconciliation-status / Add a reconciliation status from the picker
    // spectra-scenario: sheet-nested-presentation / Submitting a new option selects it and shows the order editor
    /// 驗證由選擇器新增類別、訂單來源與對帳狀態時推入新增選項頁，寫入後選起並回到表單
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("新增名稱主檔後選起新的選項並回到表單")
    func addOption_名稱主檔_寫入並選起後回到表單() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let seed = OrderEditSeed.New(campaignName: nil)
            let handle = await OrderEditStoreTestSupport.openForm(seed, in: environment)
            let host = handle.host

            // When
            let categoryPath = submit("美妝", adding: .category, from: .category, to: host)
            await host.waitUntil { $0.editor?.form.categories == ["美妝"] }
            let afterCategory = host.viewState
            let orderSourcePath = submit("IG", adding: .orderSource, from: .orderSource, to: host)
            await host.waitUntil { $0.editor?.form.orderSource == "IG" }
            let afterOrderSource = host.viewState
            let statusPath = submit(
                "待對帳",
                adding: .reconciliationStatus,
                from: .reconciliationStatus,
                to: host
            )
            await host.waitUntil { $0.editor?.form.reconciliationStatus == "待對帳" }
            let afterStatus = host.viewState

            // Then
            let catalog = await SharedLookupTestAccess(environment: environment)
                .fetchCatalog().catalog
            let states = [afterCategory, afterOrderSource, afterStatus]
            #expect(categoryPath == [.picker(.category), .addOption(.category)])
            #expect(orderSourcePath == [.picker(.orderSource), .addOption(.orderSource)])
            #expect(
                statusPath == [
                    .picker(.reconciliationStatus),
                    .addOption(.reconciliationStatus),
                ]
            )
            #expect(states.map { $0.visiblePath(localRoute: nil) } == [[], [], []])
            #expect(states.allSatisfy { $0.addOption == nil })
            #expect(catalog.categories == ["美妝"])
            #expect(catalog.orderSources == ["IG"])
            #expect(catalog.reconciliationStatuses == ["待對帳"])
            #expect(handle.close().isEmpty)
        }
    }

    // spectra-scenario: option-picker / Add a payment method via the editor sheet
    /// 驗證新增無卡付款方式後選起並回到表單，目前的訂單來源接受它，表單改為顯示無卡欄位
    ///
    /// - Throws: 建立資料庫、寫入主檔或關閉資料庫失敗時丟出錯誤
    @Test("新增付款方式後選起，目前的訂單來源接受它")
    func addOption_無卡付款方式_選起並連到訂單來源() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let lookupAccess = SharedLookupTestAccess(environment: environment)
            try await lookupAccess.putOrderSource(.fixture(name: "IG"))
            let seed = OrderEditSeed.New(campaignName: nil)
            let handle = await OrderEditStoreTestSupport.openForm(seed, in: environment)
            let host = handle.host
            host.send(Intent.OrderSourceSelected(name: "IG"))
            host.send(Intent.PickerOpened(picker: .PAYMENT_METHOD))
            host.send(Intent.AddOptionTapped(kind: .PAYMENT_METHOD))
            let bindings = OrderEditBindings(host: host, editor: .sample)

            // When
            bindings.addOptionName.wrappedValue = "無卡分期"
            bindings.addOptionIsCardless.wrappedValue = true
            host.send(Intent.AddOptionSubmitted.shared)
            await host.waitUntil { $0.editor?.form.paymentMethod == "無卡分期" }

            // Then
            let catalog = await lookupAccess.fetchCatalog().catalog
            let editor = host.viewState.editor
            #expect(host.viewState.visiblePath(localRoute: nil) == [])
            #expect(editor?.options.paymentMethods == ["無卡分期"])
            #expect(editor?.flags.isCardless == true)
            #expect(
                catalog.paymentMethods == [
                    PaymentMethodInfo(name: "無卡分期", isCardless: true, isBankTransfer: false),
                ]
            )
            #expect(
                catalog.orderSourceInfos.map(\.acceptedPaymentMethods)
                    == [[AcceptedPaymentMethod(paymentMethodName: "無卡分期", fees: [])]]
            )
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證匯款付款方式的分類一併寫入主檔
    ///
    /// - Throws: 建立資料庫、寫入主檔或關閉資料庫失敗時丟出錯誤
    @Test("新增匯款付款方式時寫入分類")
    func addOption_匯款付款方式_寫入分類() async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let lookupAccess = SharedLookupTestAccess(environment: environment)
            try await lookupAccess.putOrderSource(.fixture(name: "IG"))
            let seed = OrderEditSeed.New(campaignName: nil)
            let handle = await OrderEditStoreTestSupport.openForm(seed, in: environment)
            let host = handle.host
            host.send(Intent.OrderSourceSelected(name: "IG"))
            host.send(Intent.AddOptionTapped(kind: .PAYMENT_METHOD))
            let bindings = OrderEditBindings(host: host, editor: .sample)

            // When
            bindings.addOptionName.wrappedValue = "銀行匯款"
            bindings.addOptionIsBankTransfer.wrappedValue = true
            host.send(Intent.AddOptionSubmitted.shared)
            await host.waitUntil { $0.editor?.form.paymentMethod == "銀行匯款" }

            // Then
            let catalog = await lookupAccess.fetchCatalog().catalog
            #expect(host.viewState.editor?.flags.showsReconciliationStatus == true)
            #expect(
                catalog.paymentMethods == [
                    PaymentMethodInfo(name: "銀行匯款", isCardless: false, isBankTransfer: true),
                ]
            )
            #expect(handle.close().isEmpty)
        }
    }

    // spectra-scenario: option-picker / Saving a new option fails
    // spectra-scenario: sheet-nested-presentation / Adding an option fails
    /// 驗證四種主檔寫入失敗時新增選項頁、選擇器與輸入都留著並說明原因，按返回後放棄輸入回到選擇器
    ///
    /// - Parameter kind: 要新增的主檔種類
    /// - Throws: 建立資料庫、寫入主檔或關閉資料庫失敗時丟出錯誤
    @Test("新增失敗時留在新增頁並保留輸入", arguments: OrderEditOptionKind.allCases)
    func addOption_寫入失敗_保留輸入並說明原因(kind: OrderEditOptionKind) async throws {
        try await SharedLedgerTestSupport.withLedger(
            rejectingInsertsInto: tableName(of: kind)
        ) { @MainActor environment in
            // Given
            let handle = try await openForm(adding: kind, in: environment)
            let host = handle.host
            let picker = optionPicker(of: kind)
            let route: [OrderEditRoute] = [.picker(picker), .addOption(kind)]
            let form = host.viewState.editor?.form

            // When
            _ = submit("美妝", adding: kind, from: picker, to: host)
            let submitting = host.viewState
            await host.waitUntil { $0.addOption?.hasFailed == true }
            let failed = host.viewState
            leave(to: [.picker(picker)], from: host)

            // Then
            #expect(submitting.addOption?.isSaving == true)
            #expect(submitting.addOptionFailureMessage == nil)
            #expect(
                failed.addOption
                    == OrderEditAddOption(kind: kind, name: "美妝", canSubmit: true, hasFailed: true)
            )
            #expect(failed.visiblePath(localRoute: nil) == route)
            #expect(failed.editor?.form == form)
            #expect(!failed.isPresentingModal)
            #expect(
                failed.addOption?.problemNotice(locale: AppLanguage.traditionalChinese.locale)
                    == BLFormProblemNotice(reason: .saveFailed, message: failureText(of: kind))
            )
            #expect(host.viewState.addOption == nil)
            #expect(host.viewState.problem == nil)
            #expect(host.viewState.visiblePath(localRoute: nil) == [.picker(picker)])
            #expect(host.viewState.editor?.form == form)
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證寫入失敗後改名再送一次，寫入成功並回到表單
    ///
    /// - Throws: 建立或關閉資料庫失敗時丟出錯誤
    @Test("失敗後再送一次可以成功")
    func addOption_失敗後再送_寫入並選起() async throws {
        // 只擋下這個名稱，換一個名稱再送才寫得進去
        try await SharedLedgerTestSupport.withLedger(
            rejectingInsertsInto: "Category WHEN NEW.name = '美妝'"
        ) { @MainActor environment in
            // Given
            let handle = try await openForm(adding: .category, in: environment)
            let host = handle.host
            _ = submit("美妝", adding: .category, from: .category, to: host)
            await host.waitUntil { $0.addOption?.hasFailed == true }

            // When
            host.send(Intent.AddOptionNameChanged(name: "精品"))
            host.send(Intent.AddOptionSubmitted.shared)
            await host.waitUntil { $0.editor?.form.categories == ["精品"] }

            // Then
            let catalog = await SharedLookupTestAccess(environment: environment)
                .fetchCatalog().catalog
            #expect(host.viewState.addOption == nil)
            #expect(host.viewState.visiblePath(localRoute: nil) == [])
            #expect(catalog.categories == ["精品"])
            #expect(handle.close().isEmpty)
        }
    }

    /// 驗證四種主檔輸入到一半按返回時不詢問，直接放棄這次新增回到選擇器
    ///
    /// - Parameter kind: 要新增的主檔種類
    /// - Throws: 建立資料庫、寫入主檔或關閉資料庫失敗時丟出錯誤
    @Test("輸入中返回時不詢問，回到選擇器", arguments: OrderEditOptionKind.allCases)
    func leave_輸入中返回_直接回到選擇器(kind: OrderEditOptionKind) async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let handle = try await openForm(adding: kind, in: environment)
            let host = handle.host
            let picker = optionPicker(of: kind)
            host.send(Intent.PickerOpened(picker: picker.sharedPicker))
            host.send(Intent.AddOptionTapped(kind: kind.sharedKind))
            host.send(Intent.AddOptionNameChanged(name: "美妝"))

            // When
            leave(to: [.picker(picker)], from: host)

            // Then
            #expect(host.viewState.addOption == nil)
            #expect(!host.viewState.isPresentingModal)
            #expect(host.viewState.visiblePath(localRoute: nil) == [.picker(picker)])
            #expect(handle.close().isEmpty)
        }
    }

    // spectra-scenario: order-write-integrity / Leaving the add form does not cancel the write
    /// 驗證四種主檔寫入中按返回後停在選擇器，寫完之前不能關閉表單；寫入成功後只更新選項，
    /// 不選起也不關閉選擇器
    ///
    /// - Parameter kind: 要新增的主檔種類
    /// - Throws: 建立資料庫、寫入主檔或關閉資料庫失敗時丟出錯誤
    @Test("寫入中返回、之後成功，只更新選項", arguments: OrderEditOptionKind.allCases)
    func leave_寫入中返回後成功_只更新選項(kind: OrderEditOptionKind) async throws {
        try await SharedLedgerTestSupport.withLedger { @MainActor environment in
            // Given
            let handle = try await openForm(adding: kind, in: environment)
            let host = handle.host
            let picker = optionPicker(of: kind)
            let form = host.viewState.editor?.form
            _ = submit("美妝", adding: kind, from: picker, to: host)

            // When
            leave(to: [.picker(picker)], from: host)
            let whileSaving = host.viewState
            await host.waitUntil { $0.editor?.flags.isAddingInBackground == false }

            // Then
            #expect(whileSaving.visiblePath(localRoute: nil) == [.picker(picker)])
            #expect(whileSaving.isDismissDisabled)
            #expect(whileSaving.isCloseDisabled)
            #expect(!host.viewState.isCloseDisabled)
            #expect(options(of: kind, in: host.viewState).contains("美妝"))
            #expect(host.viewState.editor?.form == form)
            #expect(host.viewState.problem == nil)
            #expect(host.viewState.visiblePath(localRoute: nil) == [.picker(picker)])
            #expect(handle.close().isEmpty)
        }
    }

    // spectra-scenario: order-write-integrity / A write that fails after leaving the add form is reported
    /// 驗證四種主檔寫入中連按兩次返回回到表單，之後寫入失敗時由表單說明，按知道了後可以再開選擇器
    ///
    /// - Parameter kind: 要新增的主檔種類
    /// - Throws: 建立資料庫、寫入主檔或關閉資料庫失敗時丟出錯誤
    @Test("寫入中返回、之後失敗，由表單說明", arguments: OrderEditOptionKind.allCases)
    func leave_寫入中返回後失敗_由表單說明(kind: OrderEditOptionKind) async throws {
        try await SharedLedgerTestSupport.withLedger(
            rejectingInsertsInto: tableName(of: kind)
        ) { @MainActor environment in
            // Given
            let handle = try await openForm(adding: kind, in: environment)
            let host = handle.host
            let picker = optionPicker(of: kind)
            let form = host.viewState.editor?.form
            _ = submit("美妝", adding: kind, from: picker, to: host)

            // When
            leave(to: [.picker(picker)], from: host)
            leave(to: [], from: host)
            let whileSaving = host.viewState
            await host.waitUntil { $0.problem != nil }
            let failed = host.viewState
            host.send(Intent.ProblemDismissed.shared)
            host.send(Intent.PickerOpened(picker: picker.sharedPicker))

            // Then
            #expect(whileSaving.visiblePath(localRoute: nil) == [])
            #expect(whileSaving.isDismissDisabled)
            #expect(failed.problem == .optionNotAdded)
            #expect(failed.editor?.form == form)
            #expect(host.viewState.problem == nil)
            #expect(host.viewState.presentedPicker == picker)
            #expect(handle.close().isEmpty)
        }
    }
}

// MARK: - Nested Types

private extension OrderEditAddOptionTests {

    /// 送給共用 Store 的意圖
    typealias Intent = SharedPresentation.orderedit.OrderEditIntent

    /// 開啟表單的方式
    typealias OrderEditSeed = SharedPresentation.orderedit.OrderEditSeed
}

// MARK: - Private Method

private extension OrderEditAddOptionTests {

    /// 和畫面一樣開啟選擇器、按新增、輸入名稱後送出
    ///
    /// - Parameters:
    ///   - name: 輸入的名稱
    ///   - kind: 要新增的主檔種類
    ///   - picker: 按下新增的選擇器
    ///   - host: 可以編輯的表單
    /// - Returns: 送出前的導覽路徑
    func submit(
        _ name: String,
        adding kind: OrderEditOptionKind,
        from picker: OrderEditPicker,
        to host: OrderEditStoreFactory.Host
    ) -> [OrderEditRoute] {
        host.send(Intent.PickerOpened(picker: picker.sharedPicker))
        host.send(Intent.AddOptionTapped(kind: kind.sharedKind))
        host.send(Intent.AddOptionNameChanged(name: name))
        let path = host.viewState.visiblePath(localRoute: nil)
        host.send(Intent.AddOptionSubmitted.shared)
        return path
    }

    /// 和畫面一樣把按返回之後的路徑換成意圖送出
    ///
    /// - Parameters:
    ///   - path: 返回後的導覽路徑
    ///   - host: 可以編輯的表單
    func leave(to path: [OrderEditRoute], from host: OrderEditStoreFactory.Host) {
        for intent in host.viewState.leaveIntents(to: path) {
            host.send(intent)
        }
    }

    /// 開啟新增訂單的表單；付款方式要先選好訂單來源才能新增
    ///
    /// - Parameters:
    ///   - kind: 要新增的主檔種類
    ///   - environment: 共用物件
    /// - Returns: 可以編輯的表單
    /// - Throws: 寫入訂單來源失敗時丟出錯誤
    func openForm(
        adding kind: OrderEditOptionKind,
        in environment: KotlinReference<SharedEnvironment>
    ) async throws -> OrderEditStoreFactory.Handle {
        let seed = OrderEditSeed.New(campaignName: nil)
        guard kind == .paymentMethod else {
            return await OrderEditStoreTestSupport.openForm(seed, in: environment)
        }
        try await SharedLookupTestAccess(environment: environment)
            .putOrderSource(.fixture(name: "IG"))
        let handle = await OrderEditStoreTestSupport.openForm(seed, in: environment)
        handle.host.send(Intent.OrderSourceSelected(name: "IG"))
        return handle
    }

    /// 取得選起這種主檔的選擇器
    ///
    /// - Parameter kind: 主檔種類
    /// - Returns: 對應的選擇器
    func optionPicker(of kind: OrderEditOptionKind) -> OrderEditPicker {
        switch kind {
        case .orderSource:
            .orderSource

        case .category:
            .category

        case .paymentMethod:
            .paymentMethod

        case .reconciliationStatus:
            .reconciliationStatus
        }
    }

    /// 取得這種主檔的資料表名稱
    ///
    /// - Parameter kind: 主檔種類
    /// - Returns: 共用資料庫的資料表名稱
    func tableName(of kind: OrderEditOptionKind) -> String {
        switch kind {
        case .orderSource:
            "OrderSource"

        case .category:
            "Category"

        case .paymentMethod:
            "PaymentMethod"

        case .reconciliationStatus:
            "ReconciliationStatus"
        }
    }

    /// 取得新增失敗時頁內的說明
    ///
    /// - Parameter kind: 主檔種類
    /// - Returns: 正體中文的說明
    func failureText(of kind: OrderEditOptionKind) -> String {
        switch kind {
        case .orderSource:
            "訂單來源新增失敗，請稍後再試。"

        case .category:
            "商品類別新增失敗，請稍後再試。"

        case .paymentMethod:
            "付款方式新增失敗，請稍後再試。"

        case .reconciliationStatus:
            "對帳狀態新增失敗，請稍後再試。"
        }
    }

    /// 取得選擇器目前列出的選項
    ///
    /// - Parameters:
    ///   - kind: 主檔種類
    ///   - state: 表單目前的值
    /// - Returns: 選項的名稱；表單不能編輯時為空陣列
    func options(of kind: OrderEditOptionKind, in state: OrderEditViewState) -> [String] {
        guard let options = state.editor?.options else {
            return []
        }
        switch kind {
        case .orderSource:
            return options.orderSources

        case .category:
            return options.categories

        case .paymentMethod:
            return options.paymentMethods

        case .reconciliationStatus:
            return options.reconciliationStatuses
        }
    }
}
