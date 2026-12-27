//
//  SharedTelemetryCollector.swift
//  BuyLedger
//
//  Created by Leo Ho on 2026/12/27.
//

import BuyLedgerSharedCapabilities
import KotlinRuntime

/// 把共用程式碼收到的同意或不同意交給 `TelemetryService`
final class SharedTelemetryCollector: KotlinBase, SharedCapabilities.TelemetryCollector {

    // MARK: - Properties

    /// 取用遙測服務
    private let makeService: MakeService

    // MARK: - Init

    /// 指定取用遙測服務的方式，建立時不取用服務
    ///
    /// - Parameter makeService: 每次呼叫時取用遙測服務
    init(makeService: @escaping MakeService) {
        self.makeService = makeService
        super.init()
    }

    // MARK: - Internal Method

    /// 套用使用者改變後的選擇，返回時已經生效
    ///
    /// - Parameter consent: 使用者目前的選擇
    /// - Throws: 呼叫端被取消時丟出 `CancellationError`
    func applyConsent(consent: SharedCapabilities.TelemetryConsent) async throws {
        try Task.checkCancellation()
        makeService().setCollectionAllowed(TelemetryConsent(consent).isAllowed)
    }
}

// MARK: - Nested Types

extension SharedTelemetryCollector {

    /// 取用遙測服務
    ///
    /// - Returns: 目前使用的遙測服務
    typealias MakeService = @Sendable () -> TelemetryService
}
