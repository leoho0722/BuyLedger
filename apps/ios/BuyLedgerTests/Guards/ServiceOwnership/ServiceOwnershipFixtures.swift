//
//  ServiceOwnershipFixtures.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/16.
//

import Foundation

/// 服務擁有權守門測試共用的服務宣告片段
struct ServiceOwnershipFixtures {}

// MARK: - Internal Method

extension ServiceOwnershipFixtures {

    /// 建立引用案例共用的服務宣告清單，擁有者由各檔的字面值路徑決定
    ///
    /// - Returns: 引用案例共用的服務宣告
    func referenceServices() -> [ServiceOwnershipModels.SourceFile] {
        [
            serviceSource(
                path: "Features/Orders/Data/OrderService.swift",
                typeName: "OrderService"
            ),
            serviceSource(
                path: "Features/Lookups/Data/LookupService.swift",
                typeName: "LookupService"
            ),
            serviceSource(
                path: "Core/Currency/CurrencyMetadataService.swift",
                typeName: "CurrencyMetadataService"
            ),
            serviceSource(
                path: "Core/Telemetry/TelemetryService.swift",
                typeName: "TelemetryService"
            ),
        ]
    }

    /// 以測試字面值組成一個服務的宣告片段，不執行片段程式碼
    ///
    /// - Parameters:
    ///   - path: 宣告所在的相對路徑
    ///   - typeName: 服務型別名稱
    /// - Returns: 含型別宣告的測試原始碼
    func serviceSource(path: String, typeName: String) -> ServiceOwnershipModels.SourceFile {
        ServiceOwnershipModels.SourceFile(
            path: path,
            contents: """
            struct \(typeName): Sendable {
                var run: @Sendable () -> Void = {}
            }
            """
        )
    }
}
