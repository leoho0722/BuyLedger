//
//  ServiceOwnershipScanTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/16.
//

import Testing

/// 服務擁有權的單元測試，涵蓋專屬服務的取用邊界
struct ServiceOwnershipScanTests {

    // spectra-scenario: app-layer-boundaries / Cross-feature work goes through the shared repository
    /// 驗證正式原始碼中的功能只取得自己擁有或共用的服務，有跨功能引用時列出各處的檔案、行號與服務
    ///
    /// - Throws: 原始碼根目錄、宣告收集或檔案讀取失敗時丟出錯誤
    @Test
    func scan_正式原始碼_不跨功能取得專屬服務() throws {
        // Given
        let scanner = ServiceOwnershipScanner(snapshot: try GuardSourceSnapshots.blankedApp.get())

        // When
        let result = try scanner.scan()

        // Then
        #expect(result.foreignReferences.isEmpty, "跨功能服務引用：\(result.foreignReferences)")
    }

    /// 驗證沒有檔案或適用的服務宣告時，掃描丟出 `noServiceDeclarations`，不得視為通過
    ///
    /// - Parameter files: 沒有適用服務宣告的記憶體片段
    /// - Throws: 掃描沒有丟出預期錯誤時由 `#require` 丟出
    /// - Note: 只認宣告在檔案最外層的服務型別，使用服務的屬性、擴充與巢狀型別都不算
    @Test(arguments: [
        [ServiceOwnershipModels.SourceFile](),
        [
            ServiceOwnershipModels.SourceFile(
                path: "Features/Orders/Data/OrderReader.swift",
                contents: "struct Other { var orderService: OrderService }"
            ),
        ],
        [
            ServiceOwnershipModels.SourceFile(
                path: "Features/Orders/Data/OrderService+Preview.swift",
                contents: "extension OrderService { static var previewValue: Self { Self() } }"
            ),
        ],
        [
            ServiceOwnershipModels.SourceFile(
                path: "Features/Orders/Data/OrderReader.swift",
                contents: "enum Other { struct OrderService {} }"
            ),
        ],
    ])
    func scan_沒有適用服務宣告_回報零宣告錯誤(files: [ServiceOwnershipModels.SourceFile]) throws {
        // Given
        var actualError: ServiceOwnershipModels.ScanError?

        // When
        do {
            _ = try ServiceOwnershipScanner(files: files).scan()
        } catch {
            actualError = error
        }

        // Then
        let error = try #require(actualError)
        let hasNoServiceDeclarations: Bool
        if case .noServiceDeclarations = error {
            hasNoServiceDeclarations = true
        } else {
            hasNoServiceDeclarations = false
        }
        #expect(hasNoServiceDeclarations, "應回報沒有服務宣告：\(error)")
    }

    /// 驗證服務的所屬功能由宣告檔的目錄決定，Core 的服務沒有所屬功能
    ///
    /// - Throws: 掃描沒有適用的服務宣告時丟出 `noServiceDeclarations`
    @Test
    func scan_功能與共用服務宣告_保留目錄擁有者() throws {
        // Given
        let files = ServiceOwnershipFixtures().referenceServices()

        // When
        let result = try ServiceOwnershipScanner(files: files).scan()

        // Then
        #expect(
            result.services.map(\.typeName).sorted() == [
                "CurrencyMetadataService",
                "LookupService",
                "OrderService",
                "TelemetryService",
            ]
        )
        #expect(
            result.services.filter { $0.owner == "Orders" }.map(\.typeName) == ["OrderService"]
        )
        #expect(
            result.services.filter { $0.owner == "Lookups" }.map(\.typeName) == ["LookupService"]
        )
        #expect(
            result.services.filter { $0.owner == nil }.map(\.typeName).sorted() == [
                "CurrencyMetadataService",
                "TelemetryService",
            ]
        )
    }
}
