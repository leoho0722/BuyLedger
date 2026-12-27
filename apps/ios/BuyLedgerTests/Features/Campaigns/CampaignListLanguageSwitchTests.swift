//
//  CampaignListLanguageSwitchTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedPresentation
import SwiftUI
import Testing
import UIKit

@testable import BuyLedger

/// 驗證開著的開團清單停在失敗畫面時換語言，標題與畫面文字跟著換
@MainActor
struct CampaignListLanguageSwitchTests {

    // spectra-scenario: app-localization / Open screens update when the App language changes
    // spectra-scenario: app-localization / Root titles update in both directions
    /// 驗證換語言後看到的內容與一開始就以英文開啟相同，換回正體中文時標題跟著換回
    ///
    /// - Throws: 沒有可用的視窗場景或畫面畫不出來時丟出錯誤
    @Test("開著的開團清單顯示失敗畫面時換語言，標題與畫面文字跟著換", .timeLimit(.hangLimit))
    func preferencesChanged_清單停在失敗畫面_標題與文字換成新的語言() async throws {
        // Given
        let englishHost = CampaignStoreFactory.Handle(fixed: .makeSample(content: .failed)).host
        let englishWindow = try await ViewLayoutMeasurementSupport.show(
            Harness(setting: AppLanguageSetting(language: .english), host: englishHost) {}
        )
        defer { close(englishWindow) }
        let englishImage = try centerImage(of: englishWindow)
        let applied = AsyncStream<Void>.makeStream()
        let setting = AppLanguageSetting(language: .traditionalChinese)
        let host = CampaignStoreFactory.Handle(fixed: .makeSample(content: .failed)).host
        let window = try await ViewLayoutMeasurementSupport.show(
            Harness(setting: setting, host: host) { applied.continuation.yield() }
        )
        defer { close(window) }
        let chineseImage = try centerImage(of: window)
        let chineseTitle = navigationTitle(in: window)

        // When
        var preferences = SettingsSnapshot.default
        preferences.language = .english
        setting.preferencesChanged(preferences)
        for await _ in applied.stream {
            break
        }
        // 導覽列的標題比語言變更的通知晚一次畫面更新才換，要另外等
        _ = try await BoundedPolling.wait { navigationTitle(in: window) == "Campaigns" }
        let switchedImage = try centerImage(of: window)
        let switchedTitle = navigationTitle(in: window)
        preferences.language = .traditionalChinese
        setting.preferencesChanged(preferences)
        for await _ in applied.stream {
            break
        }
        _ = try await BoundedPolling.wait { navigationTitle(in: window) == "開團" }
        let restoredTitle = navigationTitle(in: window)

        // Then
        #expect(chineseTitle == "開團")
        #expect(switchedTitle == "Campaigns")
        #expect(switchedImage != chineseImage)
        #expect(switchedImage == englishImage)
        #expect(restoredTitle == "開團")
    }

    // spectra-scenario: app-localization / Open screens update when the App language changes
    /// 驗證失敗訊息依畫面的 `locale` 顯示，不是固定用系統語言
    ///
    /// - Throws: 沒有可用的視窗場景或畫面畫不出來時丟出錯誤
    @Test("載入失敗訊息依畫面的語言顯示")
    func body_套用英文locale_顯示英文訊息() async throws {
        // Given
        let key: LocalizedStringResource = "campaigns.list.message.campaignsLoadedTry"
        let englishText = AppLanguage.english.resolve(key)
        let chineseText = AppLanguage.traditionalChinese.resolve(key)

        // When
        let keyed = try await englishFailureImage(message: key)
        let english = try await englishFailureImage(
            message: LocalizedStringResource(String.LocalizationValue(englishText))
        )
        let chinese = try await englishFailureImage(
            message: LocalizedStringResource(String.LocalizationValue(chineseText))
        )

        // Then
        #expect(keyed == english)
        #expect(keyed != chinese)
    }
}

// MARK: - Nested Types

private extension CampaignListLanguageSwitchTests {

    /// 與根畫面相同，由語言設定決定清單的標題語言與 `locale`
    struct Harness: View {

        /// App 目前選用的語言
        let setting: AppLanguageSetting

        /// 停在失敗畫面的清單宿主
        let host: CampaignStoreFactory.Host

        /// 畫面套用新語言後呼叫
        let onLanguageApplied: @MainActor () -> Void

        /// 導覽堆疊中的開團清單
        var body: some View {
            NavigationStack {
                CampaignListView(
                    host: host,
                    send: { _ in },
                    language: setting.language,
                    selection: ListSelection(read: { nil }, write: { _ in })
                )
            }
            .environment(\.locale, setting.language.locale)
            .onChange(of: setting.language) {
                onLanguageApplied()
            }
        }
    }
}

// MARK: - Private Method

private extension CampaignListLanguageSwitchTests {

    /// 在英文環境顯示載入失敗畫面並畫出中段內容
    ///
    /// 文字不換行：查表得到的英文與直接寫入的英文斷行規則不同，換行後的圖片會不一樣
    ///
    /// - Parameter message: 失敗原因
    /// - Returns: 畫出的 PNG 資料
    /// - Throws: 沒有可用的視窗場景或畫面畫不出來時丟出錯誤
    func englishFailureImage(message: LocalizedStringResource) async throws -> Data {
        let window = try await ViewLayoutMeasurementSupport.show(
            BLLoadFailureView(message: message, onRetry: {})
                .environment(\.locale, AppLanguage.english.locale)
                .fixedSize(horizontal: true, vertical: false)
        )
        defer { close(window) }
        return try centerImage(of: window)
    }

    /// 畫出視窗中段、左右安全區以內的內容，失敗畫面在這個範圍內，導覽列與工具列在範圍外
    ///
    /// - Parameter window: 顯示中的視窗
    /// - Returns: 畫出的 PNG 資料
    /// - Throws: 視窗畫不出內容時 `#require` 丟出錯誤
    /// - Note: iPhone Duo 的工具列直排在側邊的安全區，玻璃效果剛顯示時與幾秒後的畫面不同
    func centerImage(of window: UIWindow) throws -> Data {
        window.layoutIfNeeded()
        let insets = window.safeAreaInsets
        let area = window.bounds
            .inset(by: UIEdgeInsets(top: 0, left: insets.left, bottom: 0, right: insets.right))
            .insetBy(dx: 0, dy: window.bounds.height / 4)
        var isDrawn = false
        let data = UIGraphicsImageRenderer(bounds: area).pngData { _ in
            isDrawn = window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
        }
        try #require(isDrawn, "視窗畫不出內容")
        return data
    }

    /// 讀出視窗裡導覽列目前的標題
    ///
    /// - Parameter window: 顯示中的視窗
    /// - Returns: 最上層畫面的標題；找不到導覽控制器時為 `nil`
    func navigationTitle(in window: UIWindow) -> String? {
        var pending = [window.rootViewController].compactMap { $0 }
        while let controller = pending.popLast() {
            if let navigation = controller as? UINavigationController {
                return navigation.topViewController?.navigationItem.title
            }
            pending.append(contentsOf: controller.children)
        }
        return nil
    }

    /// 隱藏視窗並釋放畫面
    ///
    /// - Parameter window: 要收掉的視窗
    func close(_ window: UIWindow) {
        window.isHidden = true
        window.rootViewController = nil
    }
}
