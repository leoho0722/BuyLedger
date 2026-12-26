//
//  SnapshotOrderMergeTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/16.
//

import Foundation
import SnapshotTesting
import SwiftUI
import Testing
import UIKit

@testable import BuyLedger

/// `OrderMergeCandidateSheet` 與 `MergePhotoPickerSheet` 的快照測試，涵蓋候選清單的有無與照片挑選的選取狀態
@MainActor
struct SnapshotOrderMergeTests {

    // spectra-scenario: order-row-summary / Charged-amount variant
    /// 驗證合併候選 sheet 有可合併的候選時，依日期分組列出同客戶的訂單，畫面符合基準圖
    ///
    /// - Note: 今日與昨日的候選分屬兩個日期區段
    /// - Note: sheet 自帶 `NavigationStack`，直接呈現
    /// - Note: 尺寸為 iPhone 直向 393 × 852
    /// - Note: 在 key window 繪製，否則導覽列標題與搜尋欄會畫成近乎白色
    @Test
    func orderMergeCandidateSheet_有可合併訂單_顯示候選清單() {
        // Given
        let sections = Self.makeSections()

        // When
        let view = Self.makeCandidateSheet(sections: sections)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證合併候選 sheet 沒有任何可合併的候選時，顯示空狀態與說明文字，不顯示清單，畫面符合基準圖
    ///
    /// - Note: 空狀態為 `ContentUnavailableView`
    /// - Note: 尺寸為 iPhone 直向 393 × 852
    /// - Note: 與有候選的情境一樣在 key window 繪製
    @Test
    func orderMergeCandidateSheet_無可合併訂單_顯示空狀態() {
        // Given
        let sections: [OrderMergeSection] = []

        // When
        let view = Self.makeCandidateSheet(sections: sections)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證合併照片挑選步驟收到七張照片且已選滿五張上限時，說明列出總數與上限，已選格顯示彩色勾號，畫面符合基準圖
    ///
    /// - Throws: 照片位元組無法產生時丟出，測試以失敗結束
    /// - Note: 步驟畫面在 sheet 內由導覽推入，這裡以 `NavigationStack` 包住 `MergePhotoPickerSheet`
    /// - Note: 標題使用照片挑選步驟的導覽標題文字
    /// - Note: 導覽列的確認鈕不在快照內
    /// - Note: 照片為固定顏色的 PNG，直接放進照片格，不經過非同步的讀檔
    /// - Note: 尺寸為 iPhone 直向 393 × 852
    @Test
    func mergePhotoPickerSheet_七張照片選滿上限_顯示已選與未選照片() throws {
        // Given
        let images = try Self.makeMergeImages(count: 7)

        // When
        let view = Self.makePhotoPicker(images: images, selectedIndices: [0, 1, 2, 3, 4])

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證合併照片挑選步驟只保留部分照片時，未選取的格子降低透明度並以空心圓標示，畫面符合基準圖
    ///
    /// - Throws: 照片位元組無法產生時丟出，測試以失敗結束
    /// - Note: 選取索引為 0、2、4，索引 1、3、5、6 未選取
    /// - Note: 已選格維持彩色勾號
    /// - Note: 步驟畫面以 `NavigationStack` 包住 `MergePhotoPickerSheet`
    /// - Note: 尺寸為 iPhone 直向 393 × 852
    /// - Note: 照片與滿額測試相同
    @Test
    func mergePhotoPickerSheet_七張照片只選部分_顯示未選取照片() throws {
        // Given
        let images = try Self.makeMergeImages(count: 7)

        // When
        let view = Self.makePhotoPicker(images: images, selectedIndices: [0, 2, 4])

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證深色外觀與最大字級時，合併候選的客戶、金額與篩選說明都看得到，畫面符合基準圖
    ///
    /// - Parameter variant: 要驗證的外觀與字級
    @Test("合併候選清單的深色外觀與最大字級", arguments: AppearanceVariant.allCases)
    func orderMergeCandidateSheet_不同外觀與字級_候選訂單看得到(variant: AppearanceVariant) {
        // Given
        let sections = Self.makeSections()

        // When
        let view = Self.makeCandidateSheet(
            sections: sections,
            height: variant.height(regular: 852, largest: 2_400)
        )
            .environment(\.colorScheme, variant.colorScheme)
            .environment(\.dynamicTypeSize, variant.dynamicTypeSize)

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

    /// 驗證深色外觀與最大字級時，照片挑選的說明、已選與未選照片都看得到，畫面符合基準圖
    ///
    /// - Parameter variant: 要驗證的外觀與字級
    /// - Throws: 照片位元組無法產生時丟出，測試以失敗結束
    @Test("合併照片挑選的深色外觀與最大字級", arguments: AppearanceVariant.allCases)
    func mergePhotoPickerSheet_不同外觀與字級_照片與說明看得到(variant: AppearanceVariant) throws {
        // Given
        let images = try Self.makeMergeImages(count: 7)

        // When
        let view = Self.makePhotoPicker(
            images: images,
            selectedIndices: [0, 2, 4],
            height: variant.height(regular: 852, largest: 3_000)
        )
            .environment(\.colorScheme, variant.colorScheme)
            .environment(\.dynamicTypeSize, variant.dynamicTypeSize)
        let image = try TallViewImageRenderer().image(
            of: view,
            interfaceStyle: variant.interfaceStyle
        )

        // Then
        // 照片上的圓形標記每次可能有幾個像素差一個色階，容許約 100 個像素不同
        // 感知比對在高度超過 8192 像素的圖會誤判成大半不同，所以不使用
        assertSnapshot(
            of: image,
            as: .image(precision: 0.99999),
            named: variant.rawValue
        )
    }
}

// MARK: - Nested Types

extension SnapshotOrderMergeTests {

    /// 合併畫面要驗證的外觀與字級，和訂單編輯相同
    typealias AppearanceVariant = SnapshotOrderEditSectionsTests.AppearanceVariant
}

// MARK: - Private Method

private extension SnapshotOrderMergeTests {

    /// 建立今日與昨日各一筆候選的區段，昨日區段附篩選說明
    ///
    /// - Returns: 依日期由新到舊的候選區段
    static func makeSections() -> [OrderMergeSection] {
        let yesterday = TestEnvironment.fixedNow.addingTimeInterval(-86_400)
        return [
            OrderMergeSection(
                id: TestEnvironment.fixedNow,
                title: .today,
                candidates: [
                    Self.makeCandidate(id: "merge-0002", date: TestEnvironment.fixedNow),
                ],
                filterNotice: nil
            ),
            OrderMergeSection(
                id: yesterday,
                title: .yesterday,
                candidates: [Self.makeCandidate(id: "merge-0003", date: yesterday)],
                filterNotice: OrderMergeSection.FilterNotice(
                    currencyCode: "TWD",
                    customerName: "合併測試客戶"
                )
            ),
        ]
    }

    /// 以固定的候選區段建立合併候選 sheet
    ///
    /// - Parameters:
    ///   - sections: 要列出的候選區段
    ///   - height: 畫面高度
    /// - Returns: 寬 393 的 sheet
    static func makeCandidateSheet(
        sections: [OrderMergeSection],
        height: CGFloat = 852
    ) -> some View {
        OrderMergeCandidateSheet(
            host: OrderMergeStoreFactory.Handle(
                fixed: .makeSample(content: .loaded(sections))
            ).host,
            send: { _ in },
            photoLoader: .fixed()
        )
        .environment(\.locale, AppLanguage.traditionalChinese.locale)
        .frame(width: 393, height: height)
    }

    /// 以指定的照片與勾選建立照片挑選步驟
    ///
    /// - Parameters:
    ///   - images: 依序排列的照片
    ///   - selectedIndices: 已勾選的位置
    ///   - height: 畫面高度
    /// - Returns: 寬 393 的照片挑選步驟
    static func makePhotoPicker(
        images: [Image],
        selectedIndices: Set<Int>,
        height: CGFloat = 852
    ) -> some View {
        let imagesByHash = Dictionary(
            uniqueKeysWithValues: images.enumerated().map { ("photo-\($0.offset)", $0.element) }
        )
        let selection = OrderMergePhotoSelection(
            photos: images.indices.map {
                OrderMergePhotoSelection.Photo(
                    orderID: "A",
                    sha256: "photo-\($0)",
                    isSelected: selectedIndices.contains($0)
                )
            },
            maximumCount: 5
        )
        return NavigationStack {
            MergePhotoPickerSheet(selection: selection, onToggle: { _ in }) { photo in
                imagesByHash[photo.sha256]?
                    .resizable()
                    .scaledToFill()
            }
            .navigationTitle(Text("orders.merge.label.keepPhotos"))
            .navigationBarTitleDisplayMode(.inline)
        }
        .environment(\.locale, AppLanguage.traditionalChinese.locale)
        .frame(width: 393, height: height)
    }

    /// 建立沒有商品、客戶實付為 0 的候選訂單
    ///
    /// - Parameters:
    ///   - id: 訂單編號
    ///   - date: 訂單日期
    /// - Returns: 候選訂單
    static func makeCandidate(id: String, date: Date) -> OrderMergeCandidate {
        OrderMergeCandidate(
            id: id,
            customerName: "合併測試客戶",
            itemSummary: nil,
            categories: [],
            chargedAmount: 0,
            date: date
        )
    }

    /// 建立指定張數的照片，每張顏色不同，讓縮圖格可以辨識
    ///
    /// - Parameter count: 照片張數
    /// - Returns: 依序排列、由 PNG 解碼的照片
    /// - Throws: 任一張照片無法產生時丟出，測試以失敗結束
    static func makeMergeImages(count: Int) throws -> [Image] {
        try (0..<count).map {
            let content = try Self.makeMergePhoto(index: $0)
            return try #require(Image(photoData: content))
        }
    }

    /// 繪製 96 × 96 的 PNG，紅色分量依序號決定、其餘分量固定，位元組每次產生都相同且可被 `UIImage` 解碼
    ///
    /// - Parameter index: 照片序號，決定紅色分量
    /// - Returns: PNG 位元組
    /// - Throws: PNG 無法編碼時丟出，測試以失敗結束
    static func makeMergePhoto(index: Int) throws -> Data {
        let size = CGSize(width: 96, height: 96)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            let color = UIColor(
                red: CGFloat(index) / 10,
                green: 0.4,
                blue: 0.6,
                alpha: 1
            )
            color.setFill()
            UIRectFill(CGRect(origin: .zero, size: size))
        }
        return try #require(image.pngData())
    }
}
