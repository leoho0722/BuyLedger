//
//  ServiceOwnershipFixtures.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/16.
//

import Foundation

/// 服務擁有權守門測試共用的服務宣告片段
enum ServiceOwnershipFixtures {}

// MARK: - Internal Method

extension ServiceOwnershipFixtures {

    /// 建立引用案例共用的服務宣告清單，擁有者由各檔的字面值路徑決定
    ///
    /// - Returns: 引用案例共用的服務宣告
    static func referenceServices() -> [ServiceOwnershipModels.SourceFile] {
        [
            serviceSource(
                path: "Features/Orders/Data/OrderService.swift",
                typeName: "OrderService",
                implementation: """
                static func swiftData(database: any BuyLedgerDatabaseProtocol) -> Self { Self() }
                """
            ),
            serviceSource(
                path: "Features/Lookups/Data/LookupService.swift",
                typeName: "LookupService",
                implementation: "init(database: any BuyLedgerDatabaseProtocol) { self.init() }"
            ),
            serviceSource(
                path: "Core/Currency/CurrencyMetadataService.swift",
                typeName: "CurrencyMetadataService",
                implementation: "init(database: BuyLedgerDatabase) { self.init() }"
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
    ///   - implementation: 放進服務擴充的正式實作或非程式碼片段
    /// - Returns: 含型別宣告與正式實作的測試原始碼
    static func serviceSource(
        path: String,
        typeName: String,
        implementation: String = ""
    ) -> ServiceOwnershipModels.SourceFile {
        ServiceOwnershipModels.SourceFile(
            path: path,
            contents: """
            struct \(typeName): Sendable {
                var run: @Sendable () -> Void = {}
            }
            extension \(typeName) {
                \(implementation)
            }
            """
        )
    }
}
