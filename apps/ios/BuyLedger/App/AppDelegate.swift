//
//  AppDelegate.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/5/25.
//

import UIKit

/// 應用程式委派
final class AppDelegate: NSObject, UIApplicationDelegate {

    // MARK: - Properties

    /// App 完成啟動後執行的設定 (含 Firebase 初始化)，由 `BuyLedgerApp` 組裝完成後交給這裡；單元測試執行時為 `nil`
    var configureLaunch: (() -> Void)?

    // MARK: - UIApplicationDelegate

    /// App 完成啟動後執行各項啟動設定
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        assert(
            configureLaunch != nil || RuntimeEnvironment().isUnitTesting,
            "BuyLedgerApp 要在 App 完成啟動之前交出啟動設定"
        )
        configureLaunch?()
        return true
    }
}
