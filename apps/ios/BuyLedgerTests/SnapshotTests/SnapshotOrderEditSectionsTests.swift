//
//  SnapshotOrderEditSectionsTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/17.
//

import Foundation
import SnapshotTesting
import SwiftUI
import Testing
import UIKit

@testable import BuyLedger

/// `OrderEditStatusSection` 等訂單編輯表單區段的快照測試，每個區段在固定尺寸下單獨渲染
@MainActor
struct SnapshotOrderEditSectionsTests {

    /// 驗證一般既有訂單的狀態與幣別區段，顯示訂單狀態、幣別與付款方式，畫面符合基準圖
    @Test
    func orderEditStatusSection_一般既有訂單_符合基準圖() {
        // Given
        let editor = makeEditor(order: LedgerOrder.sampleOrders[0])

        // When
        let view = orderEditSection(height: 240) { _ in
            OrderEditStatusSection(
                editor: editor,
                bindings: makeBindings(editor: editor),
                send: { _ in }
            )
        }

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證一般既有訂單的收款金額區段，顯示客戶實付，畫面符合基準圖
    @Test
    func orderEditPaymentSection_一般既有訂單_符合基準圖() {
        // Given
        let editor = makeEditor(order: LedgerOrder.sampleOrders[0])

        // When
        let view = orderEditSection(height: 160) {
            OrderEditPaymentSection(
                editor: editor,
                bindings: makeBindings(editor: editor),
                focusedField: $0
            )
        }

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證一般既有訂單的開團與收款區段未歸團且收款狀態為待收款，畫面符合基準圖
    @Test
    func orderEditCampaignSection_一般既有訂單_符合基準圖() {
        // Given
        let editor = makeEditor(order: LedgerOrder.sampleOrders[0])

        // When
        let view = orderEditSection(height: 200) { _ in
            OrderEditCampaignSection(
                editor: editor,
                bindings: makeBindings(editor: editor),
                send: { _ in }
            )
        }

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證一般既有訂單的成本區段，顯示商品成本與三種運費，畫面符合基準圖
    @Test
    func orderEditCostSection_一般既有訂單_符合基準圖() {
        // Given
        let editor = makeEditor(order: LedgerOrder.sampleOrders[0])

        // When
        let view = orderEditSection(height: 380) {
            OrderEditCostSection(
                bindings: makeBindings(editor: editor),
                focusedField: $0
            )
        }

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證含訂單來源帶入平台手續費的既有訂單，手續費區段顯示該筆比例與百分比輸入說明，畫面符合基準圖
    ///
    /// - Throws: 找不到樣本訂單時由 `#require` 丟出
    /// - Note: 使用同時有平台手續費 (來源為訂單來源) 與刷卡手續費 (來源為其他) 的 BL-2604-016，區段只列前者
    @Test
    func orderEditFeesSection_一般既有訂單_符合基準圖() throws {
        // Given
        let order = try #require(
            LedgerOrder.sampleOrders.first {
                $0.id == "BL-2604-016"
            }
        )
        let editor = makeEditor(order: order)

        // When
        let view = orderEditSection(height: 260) {
            OrderEditFeesSection(
                editor: editor,
                bindings: makeBindings(editor: editor),
                send: { _ in },
                focusedField: $0
            )
        }

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證含刷卡手續費 (來源為其他) 的既有訂單，其他成本區段顯示該筆比例費用、新增費用按鈕與百分比輸入說明，畫面符合基準圖
    @Test
    func orderEditOtherCostsSection_一般既有訂單_符合基準圖() {
        // Given
        let editor = makeEditor(order: LedgerOrder.sampleOrders[0])

        // When
        let view = orderEditSection(height: 260) {
            OrderEditOtherCostsSection(
                editor: editor,
                bindings: makeBindings(editor: editor),
                send: { _ in },
                focusedField: $0
            )
        }

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證一般既有訂單的商品區段，逐列顯示商品明細，畫面符合基準圖
    @Test
    func orderEditItemsSection_一般既有訂單_符合基準圖() {
        // Given
        let editor = makeEditor(order: LedgerOrder.sampleOrders[0])

        // When
        let view = orderEditSection(height: 380) {
            OrderEditItemsSection(
                editor: editor,
                bindings: makeBindings(editor: editor),
                send: { _ in },
                focusedField: $0
            )
        }

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證最大輔助字級下的商品區段，數量步進器與單價上下堆疊排列，畫面符合基準圖
    ///
    /// - Throws: 找不到樣本訂單時由 `#require` 丟出
    /// - Note: 使用名稱不超過兩行的訂單 (BL-2604-017)，避免離屏渲染把多行輸入框第三行下緣裁切
    @Test
    func orderEditItemsSection_最大輔助字級_商品列堆疊排列() throws {
        // Given
        let order = try #require(
            LedgerOrder.sampleOrders.first {
                $0.id == "BL-2604-017"
            }
        )
        let editor = makeEditor(order: order)

        // When
        let view = orderEditSection(height: 480) {
            OrderEditItemsSection(
                editor: editor,
                bindings: makeBindings(editor: editor),
                send: { _ in },
                focusedField: $0
            )
        }
        .environment(\.dynamicTypeSize, .accessibility5)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證一般既有訂單的備註區段帶入既有備註，畫面符合基準圖
    @Test
    func orderEditNotesSection_一般既有訂單_符合基準圖() {
        // Given
        let editor = makeEditor(order: LedgerOrder.sampleOrders[0])

        // When
        let view = orderEditSection(height: 180) {
            OrderEditNotesSection(notes: .constant(editor.form.notes), focusedField: $0)
        }

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證一般既有訂單的照片區段在沒有照片時，畫面符合基準圖
    @Test
    func orderEditPhotosSection_一般既有訂單_符合基準圖() {
        // Given
        let editor = makeEditor(order: LedgerOrder.sampleOrders[0])

        // When
        let view = orderEditSection(height: 160) { _ in
            OrderEditPhotosSection(
                gallery: editor.photos,
                photoLoader: .fixed(),
                send: { _ in },
                onPhotosPicked: { _ in },
                onPhotoTapped: { _ in }
            )
        }

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證一般既有訂單的原始訂單區段，顯示短版訂單編號，畫面符合基準圖
    @Test
    func orderEditOriginalSection_一般既有訂單_符合基準圖() {
        // Given
        let editor = makeEditor(order: LedgerOrder.sampleOrders[0])

        // When
        let view = orderEditSection(height: 140) { _ in
            OrderEditOriginalSection(displayID: editor.originalDisplayID)
        }

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    // spectra-scenario: order-photo-attachments / A failed photo load is visible and non-destructive
    /// 驗證照片內容讀不到時，縮圖顯示無法顯示的圖示並保留刪除鈕，畫面符合基準圖
    ///
    /// - Throws: 沒有可用的視窗場景或畫面畫不出來時丟出錯誤
    /// - Note: 讀取照片是非同步的，要顯示在視窗上，等載入器被呼叫後再擷取
    @Test(.timeLimit(.hangLimit))
    func orderEditPhotoThumbnail_照片讀不到_顯示無法顯示與刪除鈕() async throws {
        // Given
        let loadRequested = Signal()
        // 載入器與畫面更新載入階段都在主執行緒，中間沒有暫停點，等到訊號時階段已經更新
        let loader = OrderPhotoLoader(
            load: { _ async throws(PhotoLoadError) -> Data in
                loadRequested.send()
                throw .unreadable
            }
        )
        let thumbnail = OrderEditPhotoThumbnail(
            photo: OrderEditPhoto(
                id: "photo-1",
                reference: OrderPhotoReference(savedPhotoHash: "missing")
            ),
            index: 0,
            loader: loader,
            onTap: {},
            onDelete: {}
        )

        // When
        // 靠左上角放置，擷取範圍才不受裝置尺寸影響
        let window = try await ViewLayoutMeasurementSupport.show(
            thumbnail
                .padding()
                .environment(\.locale, AppLanguage.traditionalChinese.locale)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .ignoresSafeArea()
        )
        defer {
            window.isHidden = true
            window.rootViewController = nil
        }
        await loadRequested.wait()
        window.rootViewController?.view.setNeedsLayout()
        window.layoutIfNeeded()
        var isDrawn = false
        let image = UIGraphicsImageRenderer(
            bounds: CGRect(x: 0, y: 0, width: 104, height: 104)
        ).image { _ in
            isDrawn = window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }

        // Then
        try #require(isDrawn, "視窗畫不出內容")
        assertSnapshot(of: image, as: .image)
    }

    /// 驗證合併產生的訂單在開團區段把多個開團以「、」串接顯示，畫面符合基準圖
    ///
    /// - Throws: 範例訂單沒有合併訂單時由 `#require` 丟出
    @Test
    func orderEditCampaignSection_合併訂單情境_以頓號串接開團() throws {
        // Given
        let mergedOrder = try #require(
            LedgerOrder.sampleOrders.first {
                !$0.mergedSourceIDs.isEmpty
            }
        )
        let editor = makeEditor(order: mergedOrder)

        // When
        let view = orderEditSection(height: 200) { _ in
            OrderEditCampaignSection(
                editor: editor,
                bindings: makeBindings(editor: editor),
                send: { _ in }
            )
        }

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證合併情境的開團列在草稿沒有開團名稱時，英文模式顯示翻譯後的「Unassigned」，畫面符合基準圖
    ///
    /// - Throws: 範例訂單沒有合併訂單時由 `#require` 丟出
    @Test
    func orderEditCampaignSection_未歸團英文模式_顯示翻譯文字() throws {
        // Given
        let editor = try makeMergedCampaignEditor(campaignNames: [])

        // When
        let view = orderEditSection(height: 200, language: .english) { _ in
            OrderEditCampaignSection(
                editor: editor,
                bindings: makeBindings(editor: editor),
                send: { _ in }
            )
        }

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    // spectra-scenario: app-localization / Campaign name equal to a key is shown verbatim
    /// 驗證開團名稱等於本地化鍵 `orders.detail.label.unassigned` 時，英文模式的開團列以原文顯示，不翻成「Unassigned」，畫面符合基準圖
    ///
    /// - Throws: 範例訂單沒有合併訂單時由 `#require` 丟出
    /// - Note: 守的是「開團名稱等於 key 時以原文顯示」，使用者資料不可被當成 catalog key 翻譯
    @Test
    func orderEditCampaignSection_開團名稱等於本地化鍵_以原文顯示() throws {
        // Given
        let editor = try makeMergedCampaignEditor(campaignNames: ["orders.detail.label.unassigned"])

        // When
        let view = orderEditSection(height: 200, language: .english) { _ in
            OrderEditCampaignSection(
                editor: editor,
                bindings: makeBindings(editor: editor),
                send: { _ in }
            )
        }

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    // spectra-scenario: test-guard-effectiveness / Long order identifiers are shown in their short form
    /// 驗證訂單編號很長時，原始訂單區段只顯示依規則截短的短識別碼 (`displayID`)，且其值為 `BL-DRAFT-000000`，畫面符合基準圖
    @Test
    func orderEditOriginalSection_長訂單識別碼_顯示短識別碼() {
        // Given
        let longIdentifierOrder = LedgerOrder.fixture(
            id: "BL-DRAFT-00000000-0000-0000-0000-000000000000",
            customer: LedgerCustomer(name: "長編號測試", initials: "LI", tier: .regular),
            status: .quoting,
            currency: .twd,
            date: TestEnvironment.fixedNow,
            items: [LedgerOrderItem(id: UUID(1), name: "示範商品", quantity: 1, unitPrice: 1_000)],
            itemCost: 600,
            domesticShipping: 0,
            internationalShipping: 0,
            foreignDomesticShipping: 0,
            chargedAmount: 1_000,
            cardlessDeductionAmount: 0,
            cardlessSupplementAmount: 0,
            orderSource: "蝦皮",
            categories: ["美妝"],
            paymentMethod: "信用卡",
            notes: "",
            reconciliationStatus: "",
            campaignNames: [],
            paymentReceiptStatus: .pending,
            photos: [],
            mergedSourceIDs: []
        )
        let editor = makeEditor(order: longIdentifierOrder)

        // When
        let view = orderEditSection(height: 140) { _ in
            OrderEditOriginalSection(displayID: editor.originalDisplayID)
        }

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
        #expect(longIdentifierOrder.displayID == "BL-DRAFT-000000")
    }

    // spectra-scenario: order-reconciliation-status / Empty master data shows an empty state
    /// 驗證深色外觀與最大字級時，狀態、收款與開團區段的文字和超額訊息都看得到，畫面符合基準圖
    ///
    /// - Parameter variant: 要驗證的外觀與字級
    /// - Throws: 找不到主視窗時丟出，測試以失敗結束
    /// - Note: 付款方式設為無卡且折抵超額，露出紅字檢核訊息與對帳狀態列
    /// - Note: 基本資料區段含系統日期選擇器，不做像素比對
    @Test("訂單編輯狀態與收款區段的深色外觀與最大字級", arguments: AppearanceVariant.allCases)
    func orderEditUpperSections_不同外觀與字級_文字看得到(variant: AppearanceVariant) throws {
        // Given
        var editor = makeEditor(order: LedgerOrder.sampleOrders[0])
        editor.flags.isCardless = true
        editor.flags.isCardlessDeductionExceeded = true
        editor.flags.showsReconciliationStatus = true
        let bindings = makeBindings(editor: editor)

        // When
        let view = orderEditSection(height: variant.height(regular: 900, largest: 3_600)) {
            OrderEditStatusSection(editor: editor, bindings: bindings, send: { _ in })

            OrderEditPaymentSection(editor: editor, bindings: bindings, focusedField: $0)

            OrderEditCampaignSection(editor: editor, bindings: bindings, send: { _ in })
        }
            .environment(\.colorScheme, variant.colorScheme)
            .environment(\.dynamicTypeSize, variant.dynamicTypeSize)
        let image = try TallViewImageRenderer().image(
            of: view,
            interfaceStyle: variant.interfaceStyle
        )

        // Then
        assertSnapshot(of: image, as: .image, named: variant.rawValue)
    }

    /// 驗證深色外觀與最大字級時，手續費、商品與照片區段的文字和金額都看得到，畫面符合基準圖
    ///
    /// - Parameter variant: 要驗證的外觀與字級
    /// - Throws: 找不到樣本訂單時由 `#require` 丟出
    /// - Note: 手續費取有平台手續費的 BL-2604-016，商品取名稱不超過兩行的 BL-2604-017
    /// - Note: 照片區段只放無法使用與匯入失敗的說明，不放需要非同步讀取的縮圖
    @Test("訂單編輯費用與商品區段的深色外觀與最大字級", arguments: AppearanceVariant.allCases)
    func orderEditLowerSections_不同外觀與字級_文字與金額看得到(variant: AppearanceVariant) throws {
        // Given
        let feeOrder = try #require(
            LedgerOrder.sampleOrders.first {
                $0.id == "BL-2604-016"
            }
        )
        let itemOrder = try #require(
            LedgerOrder.sampleOrders.first {
                $0.id == "BL-2604-017"
            }
        )
        let feeEditor = makeEditor(order: feeOrder)
        let itemEditor = makeEditor(order: itemOrder)
        var gallery = itemEditor.photos
        gallery.unavailableCount = 1
        gallery.failedImportCount = 2

        // When
        let view = orderEditSection(height: variant.height(regular: 1_300, largest: 4_800)) {
            OrderEditFeesSection(
                editor: feeEditor,
                bindings: makeBindings(editor: feeEditor),
                send: { _ in },
                focusedField: $0
            )

            OrderEditOtherCostsSection(
                editor: feeEditor,
                bindings: makeBindings(editor: feeEditor),
                send: { _ in },
                focusedField: $0
            )

            OrderEditItemsSection(
                editor: itemEditor,
                bindings: makeBindings(editor: itemEditor),
                send: { _ in },
                focusedField: $0
            )

            OrderEditPhotosSection(
                gallery: gallery,
                photoLoader: .fixed(),
                send: { _ in },
                onPhotosPicked: { _ in },
                onPhotoTapped: { _ in }
            )
        }
            .environment(\.colorScheme, variant.colorScheme)
            .environment(\.dynamicTypeSize, variant.dynamicTypeSize)
        let image = try TallViewImageRenderer().image(
            of: view,
            interfaceStyle: variant.interfaceStyle
        )

        // Then
        assertSnapshot(of: image, as: .image, named: variant.rawValue)
    }

    /// 驗證深色外觀與最大字級時，衝突畫面兩邊的金額、明細、費用與日期都看得到，畫面符合基準圖
    ///
    /// - Parameter variant: 要驗證的外觀與字級
    /// - Throws: 找不到主視窗時丟出，測試以失敗結束
    @Test("訂單編輯衝突畫面的深色外觀與最大字級", arguments: AppearanceVariant.allCases)
    func orderEditConflictView_不同外觀與字級_兩邊內容看得到(variant: AppearanceVariant) throws {
        // Given
        let fields = makeConflictFields()

        // When
        let view = OrderEditConflictView(fields: fields, photoLoader: .fixed(), send: { _ in })
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.timeZone, TestEnvironment.fixedCalendar().timeZone)
            .environment(\.colorScheme, variant.colorScheme)
            .environment(\.dynamicTypeSize, variant.dynamicTypeSize)
            .frame(width: 393, height: variant.height(regular: 1_100, largest: 4_800))
        let image = try TallViewImageRenderer().image(
            of: view,
            interfaceStyle: variant.interfaceStyle
        )

        // Then
        assertSnapshot(of: image, as: .image, named: variant.rawValue)
    }

    // spectra-scenario: sheet-nested-presentation / Quote and exchange-rate pickers are self-contained sheets
    /// 驗證深色外觀與最大字級時，訂單表單推入的類別選擇器的清除列、選項與新增按鈕都看得到，畫面符合基準圖
    ///
    /// - Parameter variant: 要驗證的外觀與字級
    @Test("選項選擇器的深色外觀與最大字級", arguments: AppearanceVariant.allCases)
    func optionPickerSheet_不同外觀與字級_選項看得到(variant: AppearanceVariant) {
        // Given
        let options = ["美妝", "3C", "aespa Lemonade QQ 音樂限定禮包"]

        // When
        let view = OptionPickerSheet(
            title: "orders.list.label.category1",
            options: options,
            selection: .single(
                selected: "美妝",
                onSelect: { _ in },
                clear: .init(title: "orders.detail.label.unassigned", onClear: {})
            ),
            addition: .prompt(
                .init(
                    buttonTitle: "orders.edit.label.addCategory",
                    title: "orders.edit.label.addItemCategory",
                    message: "orders.edit.message.enterNewProduct",
                    placeholder: "orders.edit.label.categoryName"
                ),
                onAdd: { _ in }
            ),
            emptyState: .init(
                title: "orders.edit.label.categories",
                description: "orders.edit.message.addFirstCategory"
            )
        )
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.colorScheme, variant.colorScheme)
            .environment(\.dynamicTypeSize, variant.dynamicTypeSize)
            .frame(width: 393, height: variant.height(regular: 852, largest: 1_800))

        // Then
        assertSnapshot(
            of: view,
            as: .image(
                drawHierarchyInKeyWindow: true,
                traits: UITraitCollection(userInterfaceStyle: variant.interfaceStyle)
            ),
            named: variant.rawValue
        )
    }

    // spectra-scenario: order-reconciliation-status / Empty master data shows an empty state
    /// 驗證沒有任何對帳狀態時，訂單表單推入的對帳狀態選擇器顯示空狀態的標題與說明，畫面符合基準圖
    @Test
    func reconciliationStatusPicker_沒有任何狀態_顯示空狀態() {
        // Given
        var editor = makeEditor(order: LedgerOrder.sampleOrders[0])
        editor.options.reconciliationStatuses = []
        editor.form.reconciliationStatus = ""

        // When
        let view = NavigationStack {
            OrderEditPickerDestination(
                route: .picker(.reconciliationStatus),
                editor: editor,
                photoLoader: .fixed(),
                send: { _ in },
                onAddOption: { _ in }
            )
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證新增選項失敗時，新增選項頁在深色外觀與最大字級下仍看得到名稱與失敗原因，畫面符合基準圖
    ///
    /// - Parameter variant: 要驗證的外觀與字級
    @Test("新增選項失敗的深色外觀與最大字級", arguments: AppearanceVariant.allCases)
    func orderEditAddOptionView_寫入失敗_顯示原因(variant: AppearanceVariant) {
        // Given
        let addOption = OrderEditAddOption(
            kind: .category,
            name: "美妝",
            canSubmit: true,
            hasFailed: true
        )
        let editor = makeEditor(order: LedgerOrder.sampleOrders[0])
        let viewState = OrderEditViewState.makeSample(
            editor: editor,
            presentedPicker: .category,
            addOption: addOption
        )
        let bindings = OrderEditBindings(
            host: OrderEditStoreFactory.Handle(fixed: viewState).host,
            editor: editor
        )

        // When
        let view = NavigationStack {
            OrderEditAddOptionView(
                kind: .category,
                addOption: addOption,
                bindings: bindings,
                send: { _ in }
            )
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.colorScheme, variant.colorScheme)
            .environment(\.dynamicTypeSize, variant.dynamicTypeSize)
            .frame(width: 393, height: variant.height(regular: 852, largest: 1_800))

        // Then
        assertSnapshot(
            of: view,
            as: .image(
                drawHierarchyInKeyWindow: true,
                traits: UITraitCollection(userInterfaceStyle: variant.interfaceStyle)
            ),
            named: variant.rawValue
        )
    }

    /// 驗證深色外觀與最大字級時，付款方式編輯表單的欄位、開關與頁尾說明都看得到，畫面符合基準圖
    ///
    /// - Parameter variant: 要驗證的外觀與字級
    @Test("付款方式表單的深色外觀與最大字級", arguments: AppearanceVariant.allCases)
    func paymentMethodEditorSheet_不同外觀與字級_說明看得到(variant: AppearanceVariant) {
        // Given
        let initialName = "銀行匯款"

        // When
        let view = PaymentMethodEditorSheet(
            title: "orders.lookup.label.editPaymentMethod",
            message: "orders.lookup.message.editNameTags",
            namePlaceholder: "orders.detail.label.paymentMethodName",
            submitTitle: "orders.edit.button.save",
            initialName: initialName,
            isInitialBankTransfer: true
        ) { _, _, _ in
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.colorScheme, variant.colorScheme)
            .environment(\.dynamicTypeSize, variant.dynamicTypeSize)
            .frame(width: 393, height: variant.height(regular: 852, largest: 2_400))

        // Then
        assertSnapshot(
            of: view,
            as: .image(
                drawHierarchyInKeyWindow: true,
                traits: UITraitCollection(userInterfaceStyle: variant.interfaceStyle)
            ),
            named: variant.rawValue
        )
    }
}

// MARK: - Nested Types

extension SnapshotOrderEditSectionsTests {

    /// 訂單編輯相關畫面要驗證的外觀與字級
    enum AppearanceVariant: String, CaseIterable, Sendable {

        /// 深色外觀，字級不變
        case dark

        /// 支援範圍內最大的字級 (AX3)，淺色外觀
        case largestText

        /// 顏色的外觀
        var colorScheme: ColorScheme {
            self == .dark ? .dark : .light
        }

        /// 解析動態色彩時使用的外觀
        var interfaceStyle: UIUserInterfaceStyle {
            self == .dark ? .dark : .light
        }

        /// 文字大小
        var dynamicTypeSize: DynamicTypeSize {
            self == .largestText ? .accessibility3 : .large
        }

        /// 取得看得到整個畫面內容的高度
        ///
        /// - Parameters:
        ///   - regular: 一般字級的高度
        ///   - largest: 最大字級的高度
        /// - Returns: 這個字級使用的高度
        func height(regular: CGFloat, largest: CGFloat) -> CGFloat {
            self == .largestText ? largest : regular
        }
    }
}

// MARK: - Private Method

private extension SnapshotOrderEditSectionsTests {

    /// 以既有訂單建立表單內容，和開啟這筆訂單後的內容相同
    ///
    /// - Parameter order: 表單要顯示的既有訂單；付款方式都不是無卡，也不需要對帳狀態
    /// - Returns: 沒有修改過、沒有照片的表單內容
    func makeEditor(order: LedgerOrder) -> OrderEditEditor {
        var editor = OrderEditEditor.sample
        editor.form = makeForm(order: order)
        editor.options.statuses = OrderStatus.allCases
        editor.flags.hasRequiredFields = true
        editor.flags.isPaymentMethodSelectable = true
        editor.flags.isMergeContext = !order.mergedSourceIDs.isEmpty
        editor.flags.hasSourceFeeRate = editor.form.sourceFees.contains { $0.calculation == .rate }
        editor.flags.hasOtherFeeRate = editor.form.otherFees.contains { $0.calculation == .rate }
        editor.originalDisplayID = order.displayID
        return editor
    }

    /// 以既有訂單建立表單輸入的內容
    ///
    /// - Parameter order: 表單要顯示的既有訂單
    /// - Returns: 表單輸入的內容
    func makeForm(order: LedgerOrder) -> OrderEditForm {
        OrderEditForm(
            customerName: order.customer.name,
            orderSource: order.orderSource,
            categories: order.categories,
            status: order.status,
            currencyCode: order.currency.rawValue,
            date: order.date,
            paymentMethod: order.paymentMethod,
            reconciliationStatus: order.reconciliationStatus,
            campaignNames: order.campaignNames,
            paymentReceiptStatus: order.paymentReceiptStatus,
            itemCost: order.itemCost,
            domesticShipping: order.domesticShipping,
            internationalShipping: order.internationalShipping,
            foreignDomesticShipping: order.foreignDomesticShipping,
            chargedAmount: order.chargedAmount,
            cardlessDeductionAmount: order.cardlessDeductionAmount,
            cardlessSupplementAmount: order.cardlessSupplementAmount,
            items: order.items.map {
                OrderEditItem(
                    id: $0.id.uuidString,
                    name: $0.name,
                    quantity: $0.quantity,
                    unitPrice: $0.unitPrice
                )
            },
            sourceFees: makeFees(order.feeEntries.filter { $0.origin != .other }),
            otherFees: makeFees(order.feeEntries.filter { $0.origin == .other }),
            notes: order.notes
        )
    }

    /// 把訂單的費用換成表單的費用，比例以百分比表示
    ///
    /// - Parameter entries: 訂單的費用
    /// - Returns: 順序相同的表單費用
    func makeFees(_ entries: [OrderFeeEntry]) -> [OrderEditFee] {
        entries.map {
            OrderEditFee(name: $0.name, calculation: $0.calculation, value: $0.inputValue)
        }
    }

    /// 以範例合併訂單建立表單內容，並把開團名稱換成指定值
    ///
    /// - Parameter campaignNames: 開團名稱，空陣列代表未歸團
    /// - Returns: 處於合併情境的表單內容
    /// - Throws: 範例訂單沒有合併訂單時由 `#require` 丟出
    func makeMergedCampaignEditor(campaignNames: [String]) throws -> OrderEditEditor {
        let mergedOrder = try #require(
            LedgerOrder.sampleOrders.first {
                !$0.mergedSourceIDs.isEmpty
            }
        )
        var editor = makeEditor(order: mergedOrder)
        editor.form.campaignNames = campaignNames
        return editor
    }

    /// 建立衝突畫面要並列的欄位，涵蓋金額、長文字、商品明細、費用與日期
    ///
    /// - Returns: 兩邊內容不同的欄位
    func makeConflictFields() -> [OrderEditConflictField] {
        [
            OrderEditConflictField(
                id: "chargedAmount",
                title: "orders.edit.label.customerPayment",
                current: .amount(3_200),
                entered: .amount(1_234_567)
            ),
            OrderEditConflictField(
                id: "notes",
                title: "orders.detail.label.notes",
                current: .text("改寄超商，到貨後請先傳訊息確認取貨時間"),
                entered: .text("")
            ),
            OrderEditConflictField(
                id: "items",
                title: "orders.detail.label.itemDetails",
                current: .items([
                    OrderEditItem(id: "item-1", name: "保濕化妝水", quantity: 2, unitPrice: 580),
                ]),
                entered: .items([])
            ),
            OrderEditConflictField(
                id: "fees",
                title: "orders.lookup.label.feeItem",
                current: .fees([OrderEditFee(name: "平台手續費", calculation: .rate, value: 5)]),
                entered: .fees([])
            ),
            OrderEditConflictField(
                id: "date",
                title: "orders.edit.label.orderDate",
                current: .date(TestEnvironment.fixedNow),
                entered: .date(TestEnvironment.fixedNow.addingTimeInterval(-86_400))
            ),
        ]
    }

    /// 建立只顯示固定內容的綁定，寫入沒有作用
    ///
    /// - Parameter editor: 表單內容
    /// - Returns: 輸入元件的綁定
    func makeBindings(editor: OrderEditEditor) -> OrderEditBindings {
        let viewState = OrderEditViewState.makeSample(isNewOrder: false, editor: editor)
        return OrderEditBindings(
            host: OrderEditStoreFactory.Handle(fixed: viewState).host,
            editor: editor
        )
    }

    /// 把單一訂單編輯區段放進分組表單，固定寬度為 iPhone 直向 393
    ///
    /// - Parameters:
    ///   - height: 能容納整個區段的高度
    ///   - language: 環境套用的 App 語言，預設為正體中文
    ///   - content: 以焦點綁定建立的區段
    /// - Returns: 套用指定語系與固定尺寸的區段宿主
    /// - Note: 於 key window 渲染，離屏渲染畫不出系統分段控制等元件的選取狀態
    func orderEditSection<Content: View>(
        height: CGFloat,
        language: AppLanguage = .traditionalChinese,
        @ViewBuilder content: @escaping (
            FocusState<OrderEditViewState.FocusedField?>.Binding
        ) -> Content
    ) -> some View {
        SnapshotSectionView(content: content)
            .environment(\.locale, language.locale)
            .frame(width: 393, height: height)
    }
}
