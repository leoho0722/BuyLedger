//
//  SharedSystemSettingsOpener.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/25.
//

import BuyLedgerSharedCapabilities
import KotlinRuntime

/// 以 `OpenSettingsService` 提供共用程式碼開啟系統設定頁的能力
final class SharedSystemSettingsOpener: KotlinBase, SharedCapabilities.SystemSettingsOpener {

    // MARK: - Properties

    /// 取用開啟系統設定頁的服務
    private let makeService: MakeService

    // MARK: - Init

    /// 指定取用服務的方式，建立時不取用
    ///
    /// - Parameter makeService: 每次呼叫時取用開啟系統設定頁的服務
    init(makeService: @escaping MakeService) {
        self.makeService = makeService
        super.init()
    }

    // MARK: - Internal Method

    /// 開啟本 App 的系統設定頁，不等它顯示
    func open() {
        let service = makeService()
        Task {
            await service.open()
        }
    }
}

// MARK: - Nested Types

extension SharedSystemSettingsOpener {

    /// 取用開啟系統設定頁的服務
    ///
    /// - Returns: 目前使用的服務
    typealias MakeService = @Sendable () -> OpenSettingsService
}
