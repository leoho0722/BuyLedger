//
//  OpenSettingsService.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/9/28.
//

import UIKit

/// 開啟本 App 系統設定頁的操作入口；`init()` 建立正式實作
struct OpenSettingsService: Sendable {

    // MARK: - Properties

    /// 開啟 BuyLedger 的系統設定頁
    var open: Open
}

// MARK: - Init

extension OpenSettingsService {

    /// 建立正式實作，開啟本 App 的系統設定頁
    init() {
        self.init(
            open: {
                guard let url = URL(string: UIApplication.openSettingsURLString) else {
                    return
                }
                await MainActor.run {
                    guard UIApplication.shared.canOpenURL(url) else {
                        return
                    }
                    UIApplication.shared.open(url)
                }
            }
        )
    }
}

// MARK: - Nested Types

extension OpenSettingsService {

    /// `open` 的函式型別
    typealias Open = @Sendable () async -> Void
}

// MARK: - Computed Properties

#if DEBUG

extension OpenSettingsService {

    /// Preview 不開啟系統設定頁，只做空操作
    static var previewValue: Self {
        assert(
            RuntimeEnvironment().allowsPreviewStub,
            "OpenSettingsService.previewValue 只能在 Preview、UI Test 或單元測試中使用"
        )
        return Self(
            open: { }
        )
    }
}

#endif
