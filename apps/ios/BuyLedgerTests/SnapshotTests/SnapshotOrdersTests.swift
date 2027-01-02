//
//  SnapshotOrdersTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/5.
//

import Foundation
import LeoKit
import SnapshotTesting
import SwiftUI
import Testing
import UIKit

@testable import BuyLedger

/// Orders 窄版清單、寬版清單欄、單一訂單列與推入詳情的快照測試，涵蓋多選模式、深色外觀、最大字級與類別名稱
@MainActor
struct SnapshotOrdersTests {

    // MARK: - Properties

    /// 測試共用的固定時間與曆法
    private let environment = TestEnvironment()

    // spectra-scenario: order-category-filter / Dedicated category trigger is not rendered on iOS Compact
    /// 驗證 iPhone 寬度的訂單清單載入全部範例訂單後，畫面符合基準圖
    // spectra-scenario: leokit-adoption / A component that other screens still use
    @Test
    func ordersCompactView_一般訂單清單_符合基準圖() {
        // Given
        let viewState = OrderListViewState.makeSample(orders: SampleLedger().orders)

        // When
        let view = makeCompactView(viewState)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證客戶名稱與商品類別很長時，訂單列不會把頁面撐寬，左右邊距維持正常，畫面符合基準圖
    @Test
    func ordersCompactView_長內容訂單清單_避免撐寬版面() {
        // Given
        let longOrder = LedgerOrder.fixture(
            id: "BL-LONG-0001",
            customer: LedgerCustomer(
                name: "line19991030_verylongusername",
                initials: "LI",
                tier: .vip
            ),
            status: .shipping,
            date: environment.fixedNow,
            items: [LedgerOrderItem(id: UUID(1), name: "示範商品", quantity: 1, unitPrice: 1_000)],
            itemCost: 600,
            chargedAmount: 1_000,
            categories: ["aespa Lemonade QQ 音樂限定禮包"],
            paymentMethod: "信用卡"
        )
        let viewState = OrderListViewState.makeSample(orders: [longOrder])

        // When
        let view = makeCompactView(viewState)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    // spectra-scenario: app-localization / User data equal to a key stays verbatim in a shared component
    // spectra-scenario: order-row-summary / An order without items in the English interface
    /// 驗證商品類別名稱是使用者資料，等於本地化鍵時英文的訂單列仍顯示原文，同一列的狀態與沒有商品的說明則是翻譯
    @Test
    func orderRowView_英文且類別名稱等於本地化鍵_顯示原文() {
        // Given
        let order = LedgerOrder.fixture(
            id: "BL-KEY-0001",
            status: .merged,
            date: environment.fixedNow,
            categories: ["orders.list.label.merged"]
        )

        // When
        let view = OrderRowView(content: OrderRowContent(order))
            .environment(\.locale, AppLanguage.english.locale)
            .frame(width: 393)
            .padding()

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證窄版清單中同一天的三筆訂單共用一張日期卡片，另一天的一筆獨立成卡，畫面符合基準圖
    // spectra-scenario: system-component-preference / Card backgrounds remain intact
    // spectra-scenario: order-row-summary / A row in a list grouped by day
    @Test
    func ordersCompactView_同日三筆與他日一筆_符合基準圖() {
        // Given
        let now = environment.fixedNow
        let yesterday = now.addingTimeInterval(-24 * 60 * 60)
        let viewState = OrderListViewState.makeSample(
            orders: [
                makeGroupedOrder(id: "BL-GROUP-0001", customer: "小美", date: now),
                makeGroupedOrder(id: "BL-GROUP-0002", customer: "阿凱", date: now),
                makeGroupedOrder(id: "BL-GROUP-0003", customer: "小安", date: now),
                makeGroupedOrder(id: "BL-GROUP-0004", customer: "Mika", date: yesterday),
            ],
            now: now
        )

        // When
        let view = makeCompactView(viewState)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證 iPhone 寬度的訂單清單進入多選並勾選第一筆時，顯示勾選狀態與多選工具列，畫面符合基準圖
    ///
    /// - Note: 窄版與寬版的勾選列與多選工具列是同一組畫面元件
    @Test
    func ordersCompactView_多選模式_顯示勾選與工具列() {
        // Given
        let viewState = OrderListViewState.makeSample(
            orders: SampleLedger().orders,
            isSelecting: true,
            selectedOrderIDs: ["BL-2604-018"]
        )

        // When
        let view = makeCompactView(viewState)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證寬版清單欄進入多選並勾選第一筆時，清單顯示選取列，畫面符合基準圖
    ///
    /// - Note: 只拍清單欄，三欄組合由 `OrdersRegularColumnScopeUITests` 守
    /// - Note: 離屏渲染的工具列與實機不同，筆數、「⋯」「+」與多選控制項由 `OrdersRegularColumnScopeUITests` 守
    /// - Note: 水平與垂直尺寸分類都設為 `.regular` 模擬 iPad 版面，不需要 iPad 模擬器
    /// - Note: 使用離屏快照，避免 key window 尺寸造成不穩定
    @Test
    func ordersRegularListContent_寬版清單欄多選模式_顯示選取列() {
        // Given
        let viewState = OrderListViewState.makeSample(
            orders: SampleLedger().orders,
            isSelecting: true,
            selectedOrderIDs: ["BL-2604-018"]
        )

        // When
        let view = makeRegularListContent(viewState)
            .frame(width: 320, height: 768)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證訂單列的類別在沒有名稱或只有空白時不顯示標籤，有多個時以頓號串接成一個標籤，畫面符合基準圖
    // spectra-scenario: order-row-summary / Category absent
    // spectra-scenario: order-row-summary / Category absent / category rendering by value
    // spectra-scenario: order-row-summary / Category present
    @Test
    func orderRowView_沒有類別與多個類別_有名稱才顯示標籤() {
        // Given
        let categories: [[String]] = [[], ["   "], ["服飾"], ["服飾", "美妝"]]
        let contents = categories.map { names in
            OrderRowContent(
                LedgerOrder.fixture(
                    date: environment.fixedNow,
                    items: [
                        LedgerOrderItem(id: UUID(1), name: "示範商品", quantity: 1, unitPrice: 1_000),
                    ],
                    categories: names
                )
            )
        }

        // When
        let view = VStack(spacing: LKSpacing.spacing12) {
            ForEach(contents.indices, id: \.self) { index in
                OrderRowView(content: contents[index])
            }
        }
        .padding(LKSpacing.spacing16)
        .frame(width: 393)
        .background(LKColor.bgCanvas)
        .environment(\.locale, AppLanguage.traditionalChinese.locale)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證深色外觀與最大字級時，訂單列的狀態、金額與類別都看得到，畫面符合基準圖
    ///
    /// - Note: 訂單涵蓋部分到貨、已交付、已取消與出貨中，其中一筆虧損
    /// - Note: 最大字級的列改為上下排列，高度加到 5000 露出完整列表；第一筆的金額換成原本大小放不下一行的數字
    ///
    /// - Parameter variant: 要驗證的外觀與字級
    @Test("訂單清單的深色外觀與最大字級", arguments: SnapshotAppearance.darkAndLargestText)
    func ordersCompactView_不同外觀與字級_文字都看得到(variant: SnapshotAppearance) {
        // Given
        let viewState = OrderListViewState.makeSample(
            orders: makeStatusOrders(
                firstAmount: variant.isLargestText ? 12_345_678_901 : 12_800
            ),
            now: environment.fixedNow
        )

        // When
        let view = makeCompactView(
            viewState,
            height: variant.height(regular: 1_200, largest: 5_000)
        )
            .environment(\.colorScheme, variant.colorScheme)
            .environment(\.dynamicTypeSize, variant.dynamicTypeSize)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: variant.interfaceStyle)),
            named: variant.name
        )
    }

    /// 驗證寬版清單欄在深色外觀進入多選時，篩選鈕、勾選圖示與訂單卡片都看得到，畫面符合基準圖
    ///
    /// - Note: 只拍清單欄，高度加到 1200 露出全部訂單
    @Test
    func ordersRegularListContent_寬版清單欄深色外觀_文字都看得到() {
        // Given
        let viewState = OrderListViewState.makeSample(
            orders: makeStatusOrders(),
            now: environment.fixedNow,
            isSelecting: true,
            selectedOrderIDs: ["BL-STATUS-0001"]
        )

        // When
        let view = makeRegularListContent(viewState)
            .environment(\.colorScheme, .dark)
            .frame(width: 320, height: 1_200)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: .dark))
        )
    }

    /// 驗證寬版清單欄在最大輔助字級時，篩選膠囊不重疊，畫面符合基準圖
    ///
    /// - Note: 只拍清單欄，三欄組合由 `OrdersRegularColumnScopeUITests` 守
    /// - Note: 離屏渲染的工具列與實機不同，筆數、「⋯」「+」與多選控制項由 `OrdersRegularColumnScopeUITests` 守
    /// - Note: 水平與垂直尺寸分類都設為 `.regular` 模擬 iPad 版面，不需要 iPad 模擬器
    /// - Note: 使用離屏快照，避免 key window 尺寸造成不穩定
    @Test
    func ordersRegularListContent_寬版清單欄最大輔助字級_符合基準圖() {
        // Given
        let viewState = OrderListViewState.makeSample(orders: SampleLedger().orders)

        // When
        let view = makeRegularListContent(viewState)
            .environment(\.dynamicTypeSize, .accessibility5)
            .frame(width: 320, height: 768)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    // spectra-scenario: control-interaction-feedback / Disabled button is visually distinct
    /// 驗證寬版清單欄選取一筆訂單時，那一列沒有底色，外觀和其他列相同，畫面符合基準圖
    ///
    /// - Note: 選取特徵由 `OrdersRegularColumnScopeUITests` 守
    // spectra-scenario: navigation-path-integrity / The selected order row looks like the other rows
    @Test
    func ordersRegularListContent_寬版清單欄選取一筆訂單_選取的列沒有底色() {
        // Given
        let viewState = OrderListViewState.makeSample(orders: SampleLedger().orders)

        // When
        let view = makeRegularListContent(viewState, selectedOrderID: "BL-2604-018")
            .frame(width: 320, height: 768)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證大尺寸 iPhone 橫向 (水平 `regular`、垂直 `compact`，956 × 440) 的訂單頁，分欄顯示清單與詳情提示，清單欄使用整合篩選鈕，畫面符合基準圖
    ///
    /// - Note: 以 `OrdersView` 為受測的 `View` 才會依尺寸分類切換版面
    /// - Note: 使用離屏快照，避免 key window 是直向 iPhone 而裁切
    @Test
    func ordersView_大尺寸iPhone橫向_分欄顯示清單與整合篩選鈕() {
        // Given
        let viewState = OrderListViewState.makeSample(orders: SampleLedger().orders)
        let coordinator = makeCoordinator(viewState)
        coordinator.open()

        // When
        let view = OrdersView(language: .traditionalChinese)
            .environment(coordinator)
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.horizontalSizeClass, .regular)
            .environment(\.verticalSizeClass, .compact)
            .frame(width: 956, height: 440)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證 iPhone 推入含成本明細的訂單後，保留詳情導覽列與操作工具列
    @Test
    func ordersView_iPhone直向推入含成本明細訂單_符合基準圖() {
        // Given
        let orderID = "BL-ORDERS-BASELINE-001"
        let coordinator = makeCoordinator(
            orderID: orderID,
            detail: makeDetailContent(orderID: orderID)
        )
        coordinator.open()
        coordinator.showDetail(of: orderID)

        // When
        let view = OrdersView(language: .traditionalChinese)
            .environment(coordinator)
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.calendar, environment.fixedCalendar())
            .environment(\.timeZone, environment.fixedCalendar().timeZone)
            .environment(\.horizontalSizeClass, .compact)
            .environment(\.verticalSizeClass, .regular)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }
}

// MARK: - Private Method

private extension SnapshotOrdersTests {

    /// 以固定的值建立 iPhone 直向的訂單清單
    ///
    /// - Parameters:
    ///   - viewState: 清單顯示的值
    ///   - height: 畫面高度
    /// - Returns: 正體中文、寬 393 的清單
    func makeCompactView(
        _ viewState: OrderListViewState,
        height: CGFloat = 852
    ) -> some View {
        NavigationStack {
            OrdersCompactView(
                selection: ListSelection(read: { nil }, write: { _ in }),
                host: OrderListStoreFactory.Handle(fixed: viewState).host,
                send: { _ in },
                language: .traditionalChinese
            )
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.horizontalSizeClass, .compact)
            .environment(\.verticalSizeClass, .regular)
            .frame(width: 393, height: height)
    }

    /// 以固定的值建立寬版的訂單清單欄
    ///
    /// - Parameters:
    ///   - viewState: 清單顯示的值
    ///   - selectedOrderID: 詳情正在顯示的訂單；沒有選取時為 `nil`
    /// - Returns: 正體中文、尺寸分類都是 `.regular` 的清單欄
    func makeRegularListContent(
        _ viewState: OrderListViewState,
        selectedOrderID: LedgerOrder.ID? = nil
    ) -> some View {
        NavigationStack {
            OrdersRegularListContent(
                selection: ListSelection(read: { selectedOrderID }, write: { _ in }),
                host: OrderListStoreFactory.Handle(fixed: viewState).host,
                send: { _ in },
                language: .traditionalChinese
            )
        }
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.horizontalSizeClass, .regular)
            .environment(\.verticalSizeClass, .regular)
    }

    /// 建立清單顯示固定內容的 Coordinator
    ///
    /// - Parameter viewState: 清單顯示的值
    /// - Returns: 還沒開始讀取清單的 Coordinator
    func makeCoordinator(_ viewState: OrderListViewState) -> OrdersCoordinator {
        var factories = OrdersStoreFactories.previewValue
        factories.orderList = OrderListStoreFactory(
            make: {
                OrderListStoreFactory.Handle(fixed: viewState)
            }
        )
        return OrdersCoordinator(
            factories: factories,
            photoService: .previewValue,
            photoLoader: OrderPhotoLoader(photosByHash: [:]),
            navigate: { _ in }
        )
    }

    /// 建立各種狀態與正負獲利的訂單，分在兩天
    ///
    /// - Parameter firstAmount: 第一筆訂單的收款金額
    /// - Returns: 部分到貨、已交付、已取消與出貨中各一筆，已取消的一筆虧損
    func makeStatusOrders(firstAmount: Decimal = 12_800) -> [LedgerOrder] {
        let now = environment.fixedNow
        let yesterday = now.addingTimeInterval(-24 * 60 * 60)
        let examples: [(id: String, status: OrderStatus, date: Date, chargedAmount: Decimal)] = [
            ("BL-STATUS-0001", .partiallyArrived, now, firstAmount),
            ("BL-STATUS-0002", .delivered, now, 1_234_567),
            ("BL-STATUS-0003", .cancelled, yesterday, 500),
            ("BL-STATUS-0004", .shipping, yesterday, 1_000),
        ]
        return examples.map { example in
            LedgerOrder.fixture(
                id: example.id,
                customer: LedgerCustomer(name: "林書宇", initials: "SY", tier: .vip),
                status: example.status,
                date: example.date,
                items: [
                    LedgerOrderItem(id: UUID(1), name: "示範商品", quantity: 2, unitPrice: 1_000),
                ],
                itemCost: 600,
                chargedAmount: example.chargedAmount,
                categories: ["aespa Lemonade QQ 音樂限定禮包"],
                paymentMethod: "信用卡"
            )
        }
    }

    /// 建立窄版清單快照用的訂單，只設定列表顯示與日期分組所需的欄位
    ///
    /// - Parameters:
    ///   - id: 訂單識別值
    ///   - customer: 客戶名稱
    ///   - date: 訂購日期
    /// - Returns: 窄版清單快照使用的訂單
    func makeGroupedOrder(id: String, customer: String, date: Date) -> LedgerOrder {
        LedgerOrder.fixture(
            id: id,
            customer: LedgerCustomer(name: customer, initials: "AB", tier: .vip),
            status: .shipping,
            date: date,
            items: [LedgerOrderItem(id: UUID(1), name: "示範商品", quantity: 1, unitPrice: 1_000)],
            itemCost: 600,
            chargedAmount: 1_000,
            categories: ["示範類別"],
            paymentMethod: "信用卡"
        )
    }

    /// 建立清單只有一筆訂單、開啟詳情時顯示固定內容的 Coordinator
    ///
    /// - Parameters:
    ///   - orderID: 清單列出的訂單編號
    ///   - detail: 詳情顯示的內容
    /// - Returns: 還沒開始讀取清單的 Coordinator
    func makeCoordinator(
        orderID: LedgerOrder.ID,
        detail: OrderDetailContent
    ) -> OrdersCoordinator {
        let order = LedgerOrder.fixture(id: orderID, date: environment.fixedNow)
        let listViewState = OrderListViewState.makeSample(orders: [order])
        let detailViewState = OrderDetailViewState.makeSample(content: .loaded(detail))
        var factories = OrdersStoreFactories.previewValue
        factories.orderList = OrderListStoreFactory(
            make: {
                OrderListStoreFactory.Handle(fixed: listViewState)
            }
        )
        factories.orderDetail = OrderDetailStoreFactory(
            make: { _ in
                OrderDetailStoreFactory.Handle(fixed: detailViewState)
            }
        )
        return OrdersCoordinator(
            factories: factories,
            photoService: .previewValue,
            photoLoader: OrderPhotoLoader(photosByHash: [:]),
            navigate: { _ in }
        )
    }

    /// 建立含三種運費與三筆費用的詳情：收款 10,000，總成本 6,961.8，獲利 3,038.2
    ///
    /// - Parameter orderID: 訂單編號
    /// - Returns: 詳情顯示的內容
    func makeDetailContent(orderID: LedgerOrder.ID) -> OrderDetailContent {
        OrderDetailContent(
            id: orderID,
            displayID: "BL-ORDERS-BASEL",
            customerName: "林書宇",
            status: .shipping,
            date: environment.fixedNow,
            currencyCode: "JPY",
            orderSource: "蝦皮",
            categories: ["美妝"],
            campaignNames: [],
            financials: OrderDetailFinancials(
                revenue: 10_000,
                totalCost: Decimal(literal: "6961.8"),
                fees: Decimal(literal: "441.8"),
                profit: Decimal(literal: "3038.2"),
                isProfitNegative: false,
                margin: Decimal(literal: "0.30382")
            ),
            cardless: nil,
            costBreakdown: OrderDetailCostBreakdown(
                totalCost: Decimal(literal: "6961.8"),
                components: [
                    OrderDetailCostComponent(id: "itemCost", kind: .itemCost, amount: 6_000),
                    OrderDetailCostComponent(
                        id: "domesticShipping",
                        kind: .domesticShipping,
                        amount: 80
                    ),
                    OrderDetailCostComponent(
                        id: "internationalShipping",
                        kind: .internationalShipping,
                        amount: 320
                    ),
                    OrderDetailCostComponent(
                        id: "foreignDomesticShipping",
                        kind: .foreignDomesticShipping,
                        amount: 120
                    ),
                    makeFeeComponent(name: "平台手續費", index: 0, amount: 300),
                    makeFeeComponent(name: "刷卡手續費", index: 1, amount: Decimal(literal: "91.8")),
                    makeFeeComponent(name: "金流手續費", index: 2, amount: 50),
                ]
            ),
            items: [
                OrderDetailItem(id: "item-1", name: "示範商品", quantity: 1, subtotal: 30_000),
            ],
            notes: nil,
            statusOptions: OrderStatus.allCases.filter { $0 != .merged },
            canMerge: true
        )
    }

    /// 建立一個費用項目
    ///
    /// - Parameters:
    ///   - name: 費用名稱
    ///   - index: 在列出的費用中的位置
    ///   - amount: 金額
    /// - Returns: 費用的成本項目
    func makeFeeComponent(
        name: String,
        index: Int,
        amount: Decimal
    ) -> OrderDetailCostComponent {
        OrderDetailCostComponent(
            id: "fee-\(name)",
            kind: .fee(name: name, index: index),
            amount: amount
        )
    }
}
