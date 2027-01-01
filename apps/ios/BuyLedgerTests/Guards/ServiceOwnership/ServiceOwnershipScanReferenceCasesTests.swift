//
//  ServiceOwnershipScanReferenceCasesTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/16.
//

import Foundation
import Testing

/// 功能專屬服務邊界的單元測試，涵蓋各種使用服務型別的片段案例
struct ServiceOwnershipScanReferenceCasesTests {

    // spectra-scenario: app-layer-boundaries / A feature that obtains another feature's service fails the scan
    // spectra-scenario: app-layer-boundaries / A feature obtains its own service
    // spectra-scenario: app-layer-boundaries / Core services stay available to every feature
    /// 驗證各種寫法的服務引用，跨功能引用回報檔案、行號與服務，自己功能、共用服務、App 組裝根與註解或字串內的引用都不算違規
    ///
    /// - Parameter testCase: 原始碼片段與字面值違規
    /// - Throws: 掃描沒有適用的服務宣告時丟出 `noServiceDeclarations`
    @Test(arguments: ServiceOwnershipScanReferenceCasesTests.referenceCases)
    func scan_各種服務引用形式_回傳精確檔案行號與服務(testCase: ServiceOwnershipModels.ReferenceCase) throws {
        // Given
        let files = ServiceOwnershipFixtures().referenceServices() + [testCase.file]

        // When
        let result = try ServiceOwnershipScanner(files: files).scan()

        // Then
        #expect(result.foreignReferences == testCase.expected)
        #expect(result.duplicateDatabaseServices == [])
    }
}

// MARK: - Private Method

private extension ServiceOwnershipScanReferenceCasesTests {

    /// 跨功能、自己功能、共用與非程式碼引用的片段案例
    static var referenceCases: [ServiceOwnershipModels.ReferenceCase] {
        [
            ServiceOwnershipModels.ReferenceCase(
                file: ServiceOwnershipModels.SourceFile(
                    path: "Features/Campaigns/Property.swift",
                    contents: "let service: OrderService"
                ),
                expected: [
                    ServiceOwnershipModels.ReferenceViolation(
                        file: "Features/Campaigns/Property.swift",
                        line: 1,
                        service: "OrderService"
                    ),
                ]
            ),
            ServiceOwnershipModels.ReferenceCase(
                file: ServiceOwnershipModels.SourceFile(
                    path: "Features/Campaigns/Parameter.swift",
                    contents: "init(service: OrderService) {}"
                ),
                expected: [
                    ServiceOwnershipModels.ReferenceViolation(
                        file: "Features/Campaigns/Parameter.swift",
                        line: 1,
                        service: "OrderService"
                    ),
                ]
            ),
            ServiceOwnershipModels.ReferenceCase(
                file: ServiceOwnershipModels.SourceFile(
                    path: "Features/Campaigns/MultilineParameter.swift",
                    contents: """
                    init(
                        service: OrderService
                    ) {}
                    """
                ),
                expected: [
                    ServiceOwnershipModels.ReferenceViolation(
                        file: "Features/Campaigns/MultilineParameter.swift",
                        line: 2,
                        service: "OrderService"
                    ),
                ]
            ),
            ServiceOwnershipModels.ReferenceCase(
                file: ServiceOwnershipModels.SourceFile(
                    path: "Features/Campaigns/ClosureType.swift",
                    contents: """
                    struct Example {
                        let name: String
                        let fetchOrders: OrderService.FetchOrders
                    }
                    """
                ),
                expected: [
                    ServiceOwnershipModels.ReferenceViolation(
                        file: "Features/Campaigns/ClosureType.swift",
                        line: 3,
                        service: "OrderService"
                    ),
                ]
            ),
            ServiceOwnershipModels.ReferenceCase(
                file: ServiceOwnershipModels.SourceFile(
                    path: "Features/Campaigns/Factory.swift",
                    contents: "let service = OrderService.swiftData(database: database)"
                ),
                expected: [
                    ServiceOwnershipModels.ReferenceViolation(
                        file: "Features/Campaigns/Factory.swift",
                        line: 1,
                        service: "OrderService"
                    ),
                ]
            ),
            ServiceOwnershipModels.ReferenceCase(
                file: ServiceOwnershipModels.SourceFile(
                    path: "Features/Lookups/Own.swift",
                    contents: "let service: LookupService"
                ),
                expected: []
            ),
            ServiceOwnershipModels.ReferenceCase(
                file: ServiceOwnershipModels.SourceFile(
                    path: "Features/Campaigns/Core.swift",
                    contents: "let service: CurrencyMetadataService"
                ),
                expected: []
            ),
            ServiceOwnershipModels.ReferenceCase(
                file: ServiceOwnershipModels.SourceFile(
                    path: "Features/Orders/SharedApp.swift",
                    contents: "let service: TelemetryService"
                ),
                expected: []
            ),
            ServiceOwnershipModels.ReferenceCase(
                file: ServiceOwnershipModels.SourceFile(
                    path: "App/Assembly.swift",
                    contents: "let service: OrderService"
                ),
                expected: []
            ),
            ServiceOwnershipModels.ReferenceCase(
                file: ServiceOwnershipModels.SourceFile(
                    path: "Features/Campaigns/LongerName.swift",
                    contents: "let factory: OrderServiceFactory"
                ),
                expected: []
            ),
            ServiceOwnershipModels.ReferenceCase(
                file: ServiceOwnershipModels.SourceFile(
                    path: "Features/Campaigns/NonCode.swift",
                    contents: #"""
                    // let service: OrderService
                    /* let service: OrderService */
                    let normal = "let service: OrderService"
                    let multiline = """
                    let service: OrderService
                    """
                    """#
                ),
                expected: []
            ),
            ServiceOwnershipModels.ReferenceCase(
                file: ServiceOwnershipModels.SourceFile(
                    path: "Features/OrdersArchive/Prefix.swift",
                    contents: "let service: OrderService"
                ),
                expected: [
                    ServiceOwnershipModels.ReferenceViolation(
                        file: "Features/OrdersArchive/Prefix.swift",
                        line: 1,
                        service: "OrderService"
                    ),
                ]
            ),
            ServiceOwnershipModels.ReferenceCase(
                file: ServiceOwnershipModels.SourceFile(
                    path: "Features/Campaigns/Unicode.swift",
                    contents: """
                    let title = "測試🪙"
                    let service: OrderService
                    """
                ),
                expected: [
                    ServiceOwnershipModels.ReferenceViolation(
                        file: "Features/Campaigns/Unicode.swift",
                        line: 2,
                        service: "OrderService"
                    ),
                ]
            ),
        ]
    }
}
