//
//  SnapshotMoreTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/16.
//

import SnapshotTesting
import SwiftUI
import Testing
import UIKit

@testable import BuyLedger

/// `MoreView`、`SettingsView` 與 `AppLockView` 的快照測試，涵蓋更多頁籤、設定頁與 App 鎖定畫面
@MainActor
struct SnapshotMoreTests {

    /// 驗證「更多」分頁的入口清單列出工具、管理項目與設定入口，畫面符合基準圖
    ///
    /// - Note: 清單本身即含 `NavigationStack`，與分頁內容相同
    /// - Note: 使用內容固定的工廠，還沒選取任何工具時也不會建立 Store
    /// - Note: 尺寸為 iPhone 直向 393 × 852，入口清單完整落在畫面內
    @Test
    func moreView_預設清單_顯示各入口() {
        // Given
        let coordinator = makeMoreCoordinator()

        // When
        let view = MoreView(language: .traditionalChinese)
            .environment(coordinator)
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證深色外觀與最大字級時，「更多」分頁每個入口的標題、圖示與箭頭都看得到，畫面符合基準圖
    ///
    /// - Note: 最大字級的列會變高，高度加到 1600 露出全部入口
    ///
    /// - Parameter variant: 要驗證的外觀與字級
    @Test("更多分頁入口清單的深色外觀與最大字級", arguments: SettingsAppearanceVariant.allCases)
    func moreView_不同外觀與字級_入口都看得到(variant: SettingsAppearanceVariant) {
        // Given
        let coordinator = makeMoreCoordinator()

        // When
        let view = MoreView(language: .traditionalChinese)
            .environment(coordinator)
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.colorScheme, variant.colorScheme)
            .environment(\.dynamicTypeSize, variant.dynamicTypeSize)
            .frame(width: 393, height: variant == .largestText ? 1_600 : 852)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: variant.interfaceStyle)),
            named: variant.rawValue
        )
    }

    /// 驗證設定頁以預設偏好開啟時，依序顯示語言、AI 摘要、預設幣別、月度目標、App 鎖定、隱私權與版本等區段，畫面符合基準圖
    ///
    /// - Note: 包在 `NavigationStack` 內，與從「更多」推入後的畫面相同
    /// - Note: 使用固定畫面值的宿主，不建立共用 Store 也不讀寫 `UserDefaults`
    /// - Note: 版本以字面值 "1.0" 注入，不讀取 `Bundle`
    /// - Note: 表單共八個區段，高度加到 1800 露出全部列
    @Test
    func settingsView_預設偏好_顯示版本與偏好列() {
        // Given
        var viewState = SettingsViewState.sample
        viewState.appVersion = "1.0"

        // When
        let view = makeSettingsView(viewState)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證設定頁開啟 AI 摘要與 App 鎖定後，兩個開關皆為開啟，App 鎖定以 Face ID 的文案呈現，畫面符合基準圖
    ///
    /// - Note: 以預設偏好改寫 AI 摘要與 App 鎖定兩個欄位，其餘欄位維持預設值
    /// - Note: `biometryType` 以字面值 `.faceID` 注入
    /// - Note: 包在 `NavigationStack` 內
    /// - Note: 使用固定畫面值的宿主
    /// - Note: 尺寸與預設偏好的設定頁相同，為 393 × 1800
    @Test
    func settingsView_開啟AI摘要與生物辨識_顯示對應列() {
        // Given
        var viewState = SettingsViewState.sample
        viewState.isAISummaryEnabled = true
        viewState.isBiometricUnlockEnabled = true
        viewState.biometryType = .faceID
        viewState.appVersion = "1.0"

        // When
        let view = makeSettingsView(viewState)

        // Then
        assertSnapshot(of: view, as: .image)
    }

    /// 驗證深色外觀與最大字級時，設定頁各區段的標題、列與說明都看得到，畫面符合基準圖
    ///
    /// - Note: 開啟 AI 摘要與 App 鎖定，以 Face ID 的文案呈現
    /// - Note: 最大字級的列與說明會換行，高度加到 3600 露出全部區段
    ///
    /// - Parameter variant: 要驗證的外觀與字級
    @Test("設定頁的深色外觀與最大字級", arguments: SettingsAppearanceVariant.allCases)
    func settingsView_不同外觀與字級_文字都看得到(variant: SettingsAppearanceVariant) {
        // Given
        var viewState = SettingsViewState.sample
        viewState.isAISummaryEnabled = true
        viewState.isBiometricUnlockEnabled = true
        viewState.biometryType = .faceID
        viewState.appVersion = "1.0"

        // When
        let view = makeSettingsView(viewState, height: variant.height)
            .environment(\.colorScheme, variant.colorScheme)
            .environment(\.dynamicTypeSize, variant.dynamicTypeSize)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: variant.interfaceStyle)),
            named: variant.rawValue
        )
    }

    // spectra-scenario: app-lock / Device supports Face ID
    /// 驗證使用自己的 AI 摘要金鑰時，金鑰列顯示「自己的金鑰」，淺色與深色外觀都看得到，畫面符合基準圖
    ///
    /// - Note: 高度只露出語言與 AI 摘要的區段
    ///
    /// - Parameter isDark: 是否為深色外觀
    @Test("使用自己的 AI 摘要金鑰時的設定頁", arguments: [false, true])
    func settingsView_使用自己的金鑰_金鑰列顯示自己的(isDark: Bool) {
        // Given
        var viewState = SettingsViewState.sample
        viewState.isAISummaryEnabled = true
        viewState.aiKeySource = .own

        // When
        let view = makeSettingsView(viewState, height: 600)
            .environment(\.colorScheme, isDark ? .dark : .light)

        // Then
        assertSnapshot(
            of: view,
            as: .image(traits: UITraitCollection(userInterfaceStyle: isDark ? .dark : .light)),
            named: isDark ? "dark" : "light"
        )
    }

    /// 驗證 App 鎖定畫面在已啟用生物辨識且尚未驗證失敗時，顯示鎖頭、說明文字與 Face ID 解鎖鈕，畫面符合基準圖
    ///
    /// - Note: 解鎖鈕為 `.borderedProminent`，離屏渲染會整張變黑，改於 key window 渲染
    /// - Note: 尺寸為 iPhone 直向 393 × 852
    /// - Note: `AppLockView` 不依尺寸分類分流
    @Test
    func appLockView_生物辨識解鎖_顯示解鎖鈕() {
        // Given
        let viewState = AppLockViewState(biometryKind: .faceID)

        // When
        let view = AppLockView(viewState: viewState, send: { _ in })
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證 App 鎖定畫面在解鎖失敗後，於解鎖鈕上方顯示失敗說明，解鎖鈕維持可用樣式，畫面符合基準圖
    ///
    /// - Note: 只設定 `hasFailedAuthentication`，`isAuthenticating` 維持 `false`，解鎖鈕為可用狀態
    /// - Note: 解鎖鈕為 `.borderedProminent`，於 key window 渲染
    /// - Note: 尺寸為 iPhone 直向 393 × 852
    @Test
    func appLockView_解鎖失敗_顯示失敗訊息與重試鈕() {
        // Given
        let viewState = AppLockViewState(biometryKind: .faceID, hasFailedAuthentication: true)

        // When
        let view = AppLockView(viewState: viewState, send: { _ in })
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(of: view, as: .image(drawHierarchyInKeyWindow: true))
    }

    /// 驗證裝置沒有設定密碼時，App 鎖定畫面說明要先設定，不顯示驗證未完成，解鎖鈕維持可用，畫面符合基準圖
    ///
    /// - Note: 解鎖鈕為 `.borderedProminent`，於 key window 渲染
    /// - Note: 尺寸為 iPhone 直向 393 × 852
    ///
    /// - Parameter language: 顯示的語言
    @Test("裝置沒有設定密碼時說明要先設定", arguments: AppLanguage.allCases)
    func appLockView_裝置沒有設定密碼_說明要先設定(language: AppLanguage) {
        // Given
        let viewState = AppLockViewState(
            biometryKind: .unavailable,
            hasFailedAuthentication: true,
            isScreenLockMissing: true
        )

        // When
        let view = AppLockView(viewState: viewState, send: { _ in })
            .environment(\.locale, language.locale)
            .frame(width: 393, height: 852)

        // Then
        assertSnapshot(
            of: view,
            as: .image(drawHierarchyInKeyWindow: true),
            named: language.rawValue
        )
    }

    /// 驗證深色外觀與最大字級時，App 鎖定畫面的標題、說明、失敗訊息與解鎖鈕都看得到，畫面符合基準圖
    ///
    /// - Note: 解鎖鈕為 `.borderedProminent`，於 key window 渲染
    /// - Note: 最大字級的內容會換行，高度加到 1600 露出全部內容
    ///
    /// - Parameter variant: 要驗證的外觀與字級
    @Test("App 鎖定畫面的深色外觀與最大字級", arguments: SettingsAppearanceVariant.allCases)
    func appLockView_不同外觀與字級_文字都看得到(variant: SettingsAppearanceVariant) {
        // Given
        let viewState = AppLockViewState(biometryKind: .faceID, hasFailedAuthentication: true)

        // When
        let view = AppLockView(viewState: viewState, send: { _ in })
            .environment(\.locale, AppLanguage.traditionalChinese.locale)
            .environment(\.colorScheme, variant.colorScheme)
            .environment(\.dynamicTypeSize, variant.dynamicTypeSize)
            .frame(width: 393, height: variant == .largestText ? 1_600 : 852)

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

extension SnapshotMoreTests {

    /// 更多分頁、設定頁與 App 鎖定畫面要驗證的外觀與字級
    enum SettingsAppearanceVariant: String, CaseIterable, Sendable {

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

        /// 看得到全部區段的高度
        var height: CGFloat {
            self == .largestText ? 3_600 : 1_800
        }
    }
}

// MARK: - Private Method

private extension SnapshotMoreTests {

    /// 建立還沒有開啟任何工具的更多分頁 Coordinator
    ///
    /// - Returns: 使用固定內容、不讀寫任何資料的 Coordinator
    func makeMoreCoordinator() -> MoreCoordinator {
        MoreCoordinator(
            factories: .previewValue,
            appVersion: "1.0",
            legacyData: { .imported },
            makeMigrationStatusModel: { MigrationStatusModel(fixed: MigrationStatusViewState()) },
            navigate: { _ in }
        )
    }

    /// 建立從「更多」推入後的設定頁，寬度為 393
    ///
    /// - Parameters:
    ///   - viewState: 設定頁顯示的值
    ///   - height: 畫面高度
    /// - Returns: 包在 `NavigationStack` 內、送出意圖沒有作用的設定頁
    func makeSettingsView(
        _ viewState: SettingsViewState,
        height: CGFloat = 1_800
    ) -> some View {
        NavigationStack {
            SettingsView(host: SettingsStoreFactory.Handle(fixed: viewState).host, send: { _ in })
                // 沒有登記目的地時，資料遷移狀態頁的入口會顯示成不能使用
                .navigationDestination(for: SettingsView.Route.self) { _ in
                    EmptyView()
                }
        }
        .environment(\.locale, AppLanguage.traditionalChinese.locale)
        .frame(width: 393, height: height)
    }
}
