//
//  SchemaShapeGuardTests.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/11/17.
//

import CoreData
import Foundation
import SwiftData
import Testing

@testable import BuyLedger

/// 保留版本的持久化形狀測試，鎖住屬性、索引、唯一性約束與指紋
struct SchemaShapeGuardTests {

    // MARK: - Properties

    /// V15 凍結前擷取的實體形狀字面值，凍結模型時不得修改
    private static let expectedV15: [EntityShape] = [
        EntityShape(
            name: "CampaignRecord",
            versionHash: "b437087e2ff25e29845088e8b7d47cfd03a04ee9d24fc295706ad287f4760754",
            indices: #"[["binary", "id"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                closeDate|type=Swift.Optional<Foundation.Date>|optional=true|unique=false|\
                originalName=|options=[]
                id|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                notes|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                openDate|type=Foundation.Date|optional=false|unique=false|originalName=|options=[]
                settledDate|type=Swift.Optional<Foundation.Date>|optional=true|unique=false|\
                originalName=|options=[]
                statusRaw|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """
        ),
        EntityShape(
            name: "CampaignReminderRecord",
            versionHash: "a237be976861c19f672c15f0d983193cb3474c651f5e2a94a974bf8eadce7a41",
            indices: #"[]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                campaignID|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                eventIdentifier|type=Swift.String|optional=false|unique=false|originalName=|\
                options=[]
                reminderTimestamp|type=Foundation.Date|optional=false|unique=false|originalName=|\
                options=[]
                """
        ),
        EntityShape(
            name: "CategoryRecord",
            versionHash: "af552522dd8346608f793d13b6a3df9d1679afc003725fc72db94e43267edb4b",
            indices: #"[["binary", "name"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """
        ),
        EntityShape(
            name: "CurrencyMetadataRecord",
            versionHash: "667ed901a96a6a0820e03a4a4500b44001df37c6c7bc351f173021a4664b25b5",
            indices: #"[["binary", "code"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                code|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                lastUpdated|type=Foundation.Date|optional=false|unique=false|originalName=|\
                options=[]
                """
        ),
        EntityShape(
            name: "OrderRecord",
            versionHash: "214f4fedc1bf14382b9c7b5a6856eb0e4f19525bae80fe52d98f1dd9661d6fb3",
            indices: #"[]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                campaignNames|type=Swift.Array<Swift.String>|optional=false|unique=false|\
                originalName=|options=[transformable with Optional("NSSecureUnarchiveFromData")]
                cardFeeRate|type=__C.NSDecimal|optional=false|unique=false|originalName=|options=[]
                cardlessDeductionAmount|type=__C.NSDecimal|optional=false|unique=false|\
                originalName=|options=[]
                cardlessSupplementAmount|type=__C.NSDecimal|optional=false|unique=false|\
                originalName=|options=[]
                categories|type=Swift.Array<Swift.String>|optional=false|unique=false|\
                originalName=|options=[transformable with Optional("NSSecureUnarchiveFromData")]
                chargedAmount|type=__C.NSDecimal|optional=false|unique=false|originalName=|\
                options=[]
                currency|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                customer|type=BuyLedger.LedgerCustomer|optional=false|unique=false|originalName=|\
                options=[]
                date|type=Foundation.Date|optional=false|unique=false|originalName=|options=[]
                domesticShipping|type=__C.NSDecimal|optional=false|unique=false|originalName=|\
                options=[]
                foreignDomesticShipping|type=__C.NSDecimal|optional=false|unique=false|\
                originalName=|options=[]
                id|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                internationalShipping|type=__C.NSDecimal|optional=false|unique=false|originalName=|\
                options=[]
                isCashOnDelivery|type=Swift.Bool|optional=false|unique=false|originalName=|\
                options=[]
                itemCost|type=__C.NSDecimal|optional=false|unique=false|originalName=|options=[]
                items|type=Swift.Array<BuyLedger.LedgerOrderItem>|optional=false|unique=false|\
                originalName=|options=[]
                mergedSourceIDs|type=Swift.Array<Swift.String>|optional=false|unique=false|\
                originalName=|options=[transformable with Optional("NSSecureUnarchiveFromData")]
                notes|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                orderSource|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                paymentFeeRate|type=__C.NSDecimal|optional=false|unique=false|originalName=|\
                options=[]
                paymentMethod|type=Swift.String|optional=false|unique=false|originalName=|\
                options=[]
                paymentReceiptStatus|type=Swift.String|optional=false|unique=false|originalName=|\
                options=[]
                photos|type=Swift.Array<Foundation.Data>|optional=false|unique=false|originalName=|\
                options=[transformable with Optional("NSSecureUnarchiveFromData")]
                platformFeeRate|type=__C.NSDecimal|optional=false|unique=false|originalName=|\
                options=[]
                status|type=BuyLedger.OrderStatus|optional=false|unique=false|originalName=|\
                options=[]
                verificationStatus|type=Swift.String|optional=false|unique=false|originalName=|\
                options=[]
                """
        ),
        EntityShape(
            name: "OrderSourceRecord",
            versionHash: "030e3ba17bf2656c5278513d523b5625cf8a67c53b6d99899fbc1e8c5b7b5dc9",
            indices: #"[["binary", "name"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """
        ),
        EntityShape(
            name: "PaymentMethodRecord",
            versionHash: "8740beeeb83ce9f37bafb2d5bc9603876c147c7f0c76fe3f54155b469bfea160",
            indices: #"[["binary", "name"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                isBankTransfer|type=Swift.Bool|optional=false|unique=false|originalName=|options=[]
                isCardless|type=Swift.Bool|optional=false|unique=false|originalName=|options=[]
                isCashOnDelivery|type=Swift.Bool|optional=false|unique=false|originalName=|\
                options=[]
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """
        ),
        EntityShape(
            name: "SyncMeta",
            versionHash: "d3e22a00255aa969ac1c7bb13d352cd53958939c950c17a3e410478ed04d8186",
            indices: #"[]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                collection|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                deleteClock|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                deleteTombstone|type=Swift.Bool|optional=false|unique=false|originalName=|\
                options=[]
                dirtyFields|type=Swift.Array<Swift.String>|optional=false|unique=false|\
                originalName=|options=[transformable with Optional("NSSecureUnarchiveFromData")]
                entityID|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                fieldClocksJSON|type=Swift.String|optional=false|unique=false|originalName=|\
                options=[]
                lastIssuedHLC|type=Swift.String|optional=false|unique=false|originalName=|\
                options=[]
                pendingRemoteJSON|type=Swift.String|optional=false|unique=false|originalName=|\
                options=[]
                pendingStateRaw|type=Swift.String|optional=false|unique=false|originalName=|\
                options=[]
                photoRefsJSON|type=Swift.String|optional=false|unique=false|originalName=|\
                options=[]
                retryCount|type=Swift.Int|optional=false|unique=false|originalName=|options=[]
                """
        ),
        EntityShape(
            name: "SyncQueueItem",
            versionHash: "99e961a5a3cc0a906b844eb5dead6b6c77720c4f0715ee9d581a40c19a9fe386",
            indices: #"[]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                attempts|type=Swift.Int|optional=false|unique=false|originalName=|options=[]
                changedFieldsJSON|type=Swift.String|optional=false|unique=false|originalName=|\
                options=[]
                collection|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                enqueuedAt|type=Foundation.Date|optional=false|unique=false|originalName=|\
                options=[]
                entityID|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                fieldClocksJSON|type=Swift.String|optional=false|unique=false|originalName=|\
                options=[]
                opID|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                opRaw|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """
        ),
        EntityShape(
            name: "VerificationStatusRecord",
            versionHash: "68e2e21e8df760cb2564105489b87c5ee274cca6c0fda6eb5124dfa52847a55d",
            indices: #"[]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """
        ),
    ]

    /// V16 凍結前擷取的實體形狀字面值，凍結模型時不得修改
    private static let expectedV16: [EntityShape] = [
        EntityShape(
            name: "CampaignRecord",
            versionHash: "b437087e2ff25e29845088e8b7d47cfd03a04ee9d24fc295706ad287f4760754",
            indices: #"[["binary", "id"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                closeDate|type=Swift.Optional<Foundation.Date>|optional=true|unique=false|\
                originalName=|options=[]
                id|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                notes|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                openDate|type=Foundation.Date|optional=false|unique=false|originalName=|options=[]
                settledDate|type=Swift.Optional<Foundation.Date>|optional=true|unique=false|\
                originalName=|options=[]
                statusRaw|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """
        ),
        EntityShape(
            name: "CampaignReminderRecord",
            versionHash: "a237be976861c19f672c15f0d983193cb3474c651f5e2a94a974bf8eadce7a41",
            indices: #"[]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                campaignID|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                eventIdentifier|type=Swift.String|optional=false|unique=false|originalName=|\
                options=[]
                reminderTimestamp|type=Foundation.Date|optional=false|unique=false|originalName=|\
                options=[]
                """
        ),
        EntityShape(
            name: "CategoryRecord",
            versionHash: "af552522dd8346608f793d13b6a3df9d1679afc003725fc72db94e43267edb4b",
            indices: #"[["binary", "name"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """
        ),
        EntityShape(
            name: "CurrencyMetadataRecord",
            versionHash: "667ed901a96a6a0820e03a4a4500b44001df37c6c7bc351f173021a4664b25b5",
            indices: #"[["binary", "code"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                code|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                lastUpdated|type=Foundation.Date|optional=false|unique=false|originalName=|\
                options=[]
                """
        ),
        EntityShape(
            name: "OrderRecord",
            versionHash: "cccfdc1789180e4f9942d4018f6442ca04a797c423438d00741b5f99a9159273",
            indices: #"[]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                campaignNames|type=Swift.Array<Swift.String>|optional=false|unique=false|\
                originalName=|options=[transformable with Optional("NSSecureUnarchiveFromData")]
                cardFeeRate|type=__C.NSDecimal|optional=false|unique=false|originalName=|options=[]
                cardlessDeductionAmount|type=__C.NSDecimal|optional=false|unique=false|\
                originalName=|options=[]
                cardlessSupplementAmount|type=__C.NSDecimal|optional=false|unique=false|\
                originalName=|options=[]
                categories|type=Swift.Array<Swift.String>|optional=false|unique=false|\
                originalName=|options=[transformable with Optional("NSSecureUnarchiveFromData")]
                chargedAmount|type=__C.NSDecimal|optional=false|unique=false|originalName=|\
                options=[]
                currency|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                customer|type=BuyLedger.LedgerCustomer|optional=false|unique=false|originalName=|\
                options=[]
                date|type=Foundation.Date|optional=false|unique=false|originalName=|options=[]
                domesticShipping|type=__C.NSDecimal|optional=false|unique=false|originalName=|\
                options=[]
                foreignDomesticShipping|type=__C.NSDecimal|optional=false|unique=false|\
                originalName=|options=[]
                id|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                internationalShipping|type=__C.NSDecimal|optional=false|unique=false|originalName=|\
                options=[]
                isCashOnDelivery|type=Swift.Bool|optional=false|unique=false|originalName=|\
                options=[]
                itemCost|type=__C.NSDecimal|optional=false|unique=false|originalName=|options=[]
                items|type=Swift.Array<BuyLedger.LedgerOrderItem>|optional=false|unique=false|\
                originalName=|options=[]
                mergedSourceIDs|type=Swift.Array<Swift.String>|optional=false|unique=false|\
                originalName=|options=[transformable with Optional("NSSecureUnarchiveFromData")]
                notes|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                orderSource|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                paymentFeeRate|type=__C.NSDecimal|optional=false|unique=false|originalName=|\
                options=[]
                paymentMethod|type=Swift.String|optional=false|unique=false|originalName=|\
                options=[]
                paymentReceiptStatus|type=Swift.String|optional=false|unique=false|originalName=|\
                options=[]
                photos|type=Swift.Array<Foundation.Data>|optional=false|unique=false|originalName=|\
                options=[transformable with Optional("NSSecureUnarchiveFromData")]
                platformFeeRate|type=__C.NSDecimal|optional=false|unique=false|originalName=|\
                options=[]
                reconciliationStatus|type=Swift.String|optional=false|unique=false|\
                originalName=verificationStatus|options=[]
                status|type=BuyLedger.OrderStatus|optional=false|unique=false|originalName=|\
                options=[]
                """
        ),
        EntityShape(
            name: "OrderSourceRecord",
            versionHash: "030e3ba17bf2656c5278513d523b5625cf8a67c53b6d99899fbc1e8c5b7b5dc9",
            indices: #"[["binary", "name"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """
        ),
        EntityShape(
            name: "PaymentMethodRecord",
            versionHash: "8740beeeb83ce9f37bafb2d5bc9603876c147c7f0c76fe3f54155b469bfea160",
            indices: #"[["binary", "name"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                isBankTransfer|type=Swift.Bool|optional=false|unique=false|originalName=|options=[]
                isCardless|type=Swift.Bool|optional=false|unique=false|originalName=|options=[]
                isCashOnDelivery|type=Swift.Bool|optional=false|unique=false|originalName=|\
                options=[]
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """
        ),
        EntityShape(
            name: "ReconciliationStatusRecord",
            versionHash: "f001aad7434b76948ad6117ca975b494d4f4d3146c30411fa10604681f9d9b72",
            indices: #"[["binary", "name"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """
        ),
        EntityShape(
            name: "SyncMeta",
            versionHash: "d3e22a00255aa969ac1c7bb13d352cd53958939c950c17a3e410478ed04d8186",
            indices: #"[]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                collection|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                deleteClock|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                deleteTombstone|type=Swift.Bool|optional=false|unique=false|originalName=|\
                options=[]
                dirtyFields|type=Swift.Array<Swift.String>|optional=false|unique=false|\
                originalName=|options=[transformable with Optional("NSSecureUnarchiveFromData")]
                entityID|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                fieldClocksJSON|type=Swift.String|optional=false|unique=false|originalName=|\
                options=[]
                lastIssuedHLC|type=Swift.String|optional=false|unique=false|originalName=|\
                options=[]
                pendingRemoteJSON|type=Swift.String|optional=false|unique=false|originalName=|\
                options=[]
                pendingStateRaw|type=Swift.String|optional=false|unique=false|originalName=|\
                options=[]
                photoRefsJSON|type=Swift.String|optional=false|unique=false|originalName=|\
                options=[]
                retryCount|type=Swift.Int|optional=false|unique=false|originalName=|options=[]
                """
        ),
        EntityShape(
            name: "SyncQueueItem",
            versionHash: "99e961a5a3cc0a906b844eb5dead6b6c77720c4f0715ee9d581a40c19a9fe386",
            indices: #"[]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                attempts|type=Swift.Int|optional=false|unique=false|originalName=|options=[]
                changedFieldsJSON|type=Swift.String|optional=false|unique=false|originalName=|\
                options=[]
                collection|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                enqueuedAt|type=Foundation.Date|optional=false|unique=false|originalName=|\
                options=[]
                entityID|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                fieldClocksJSON|type=Swift.String|optional=false|unique=false|originalName=|\
                options=[]
                opID|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                opRaw|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """
        ),
    ]

    /// V17 凍結前擷取的實體形狀字面值，凍結模型時不得修改
    private static let expectedV17: [EntityShape] = [
        EntityShape(
            name: "CampaignRecord",
            versionHash: "b437087e2ff25e29845088e8b7d47cfd03a04ee9d24fc295706ad287f4760754",
            indices: #"[["binary", "id"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                closeDate|type=Swift.Optional<Foundation.Date>|optional=true|unique=false|\
                originalName=|options=[]
                id|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                notes|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                openDate|type=Foundation.Date|optional=false|unique=false|originalName=|options=[]
                settledDate|type=Swift.Optional<Foundation.Date>|optional=true|unique=false|\
                originalName=|options=[]
                statusRaw|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """
        ),
        EntityShape(
            name: "CampaignReminderRecord",
            versionHash: "a237be976861c19f672c15f0d983193cb3474c651f5e2a94a974bf8eadce7a41",
            indices: #"[]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                campaignID|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                eventIdentifier|type=Swift.String|optional=false|unique=false|originalName=|\
                options=[]
                reminderTimestamp|type=Foundation.Date|optional=false|unique=false|originalName=|\
                options=[]
                """
        ),
        EntityShape(
            name: "CategoryRecord",
            versionHash: "af552522dd8346608f793d13b6a3df9d1679afc003725fc72db94e43267edb4b",
            indices: #"[["binary", "name"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """
        ),
        EntityShape(
            name: "CurrencyMetadataRecord",
            versionHash: "667ed901a96a6a0820e03a4a4500b44001df37c6c7bc351f173021a4664b25b5",
            indices: #"[["binary", "code"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                code|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                lastUpdated|type=Foundation.Date|optional=false|unique=false|originalName=|\
                options=[]
                """
        ),
        EntityShape(
            name: "OrderRecord",
            versionHash: "cccfdc1789180e4f9942d4018f6442ca04a797c423438d00741b5f99a9159273",
            indices: #"[["binary", "id"], ["binary", "date"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                campaignNames|type=Swift.Array<Swift.String>|optional=false|unique=false|\
                originalName=|options=[transformable with Optional("NSSecureUnarchiveFromData")]
                cardFeeRate|type=__C.NSDecimal|optional=false|unique=false|originalName=|options=[]
                cardlessDeductionAmount|type=__C.NSDecimal|optional=false|unique=false|\
                originalName=|options=[]
                cardlessSupplementAmount|type=__C.NSDecimal|optional=false|unique=false|\
                originalName=|options=[]
                categories|type=Swift.Array<Swift.String>|optional=false|unique=false|\
                originalName=|options=[transformable with Optional("NSSecureUnarchiveFromData")]
                chargedAmount|type=__C.NSDecimal|optional=false|unique=false|originalName=|\
                options=[]
                currency|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                customer|type=BuyLedger.LedgerCustomer|optional=false|unique=false|originalName=|\
                options=[]
                date|type=Foundation.Date|optional=false|unique=false|originalName=|options=[]
                domesticShipping|type=__C.NSDecimal|optional=false|unique=false|originalName=|\
                options=[]
                foreignDomesticShipping|type=__C.NSDecimal|optional=false|unique=false|\
                originalName=|options=[]
                id|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                internationalShipping|type=__C.NSDecimal|optional=false|unique=false|originalName=|\
                options=[]
                isCashOnDelivery|type=Swift.Bool|optional=false|unique=false|originalName=|\
                options=[]
                itemCost|type=__C.NSDecimal|optional=false|unique=false|originalName=|options=[]
                items|type=Swift.Array<BuyLedger.LedgerOrderItem>|optional=false|unique=false|\
                originalName=|options=[]
                mergedSourceIDs|type=Swift.Array<Swift.String>|optional=false|unique=false|\
                originalName=|options=[transformable with Optional("NSSecureUnarchiveFromData")]
                notes|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                orderSource|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                paymentFeeRate|type=__C.NSDecimal|optional=false|unique=false|originalName=|\
                options=[]
                paymentMethod|type=Swift.String|optional=false|unique=false|originalName=|\
                options=[]
                paymentReceiptStatus|type=Swift.String|optional=false|unique=false|originalName=|\
                options=[]
                photos|type=Swift.Array<Foundation.Data>|optional=false|unique=false|originalName=|\
                options=[transformable with Optional("NSSecureUnarchiveFromData")]
                platformFeeRate|type=__C.NSDecimal|optional=false|unique=false|originalName=|\
                options=[]
                reconciliationStatus|type=Swift.String|optional=false|unique=false|\
                originalName=verificationStatus|options=[]
                status|type=BuyLedger.OrderStatus|optional=false|unique=false|originalName=|\
                options=[]
                """
        ),
        EntityShape(
            name: "OrderSourceRecord",
            versionHash: "030e3ba17bf2656c5278513d523b5625cf8a67c53b6d99899fbc1e8c5b7b5dc9",
            indices: #"[["binary", "name"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """
        ),
        EntityShape(
            name: "PaymentMethodRecord",
            versionHash: "8740beeeb83ce9f37bafb2d5bc9603876c147c7f0c76fe3f54155b469bfea160",
            indices: #"[["binary", "name"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                isBankTransfer|type=Swift.Bool|optional=false|unique=false|originalName=|options=[]
                isCardless|type=Swift.Bool|optional=false|unique=false|originalName=|options=[]
                isCashOnDelivery|type=Swift.Bool|optional=false|unique=false|originalName=|\
                options=[]
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """
        ),
        EntityShape(
            name: "ReconciliationStatusRecord",
            versionHash: "f001aad7434b76948ad6117ca975b494d4f4d3146c30411fa10604681f9d9b72",
            indices: #"[["binary", "name"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """
        ),
    ]

    // spectra-scenario: schema-migration-plan / A frozen shadow that omits an index fails the test
    // spectra-scenario: schema-migration-plan / Changing an attribute of a retained version fails the test
    /// 驗證每個保留版本與凍結前的字面值相同，差異包含版本與實體名稱
    ///
    /// - Parameter scenario: 版本型別與該版本凍結前擷取的實體形狀
    /// - Throws: 無法建立底層模型、缺少實體或指紋時由 `#require` 丟出錯誤
    @Test(arguments: [
        SchemaCase(name: "V15", versionedSchema: BuyLedgerSchemaV15.self, expected: expectedV15),
        SchemaCase(name: "V16", versionedSchema: BuyLedgerSchemaV16.self, expected: expectedV16),
        SchemaCase(name: "V17", versionedSchema: BuyLedgerSchemaV17.self, expected: expectedV17),
    ])
    func schema_保留版本_形狀與凍結前字面值相同(scenario: SchemaCase) throws {
        // Given
        let expectedNames = scenario.expected.map(\.name)
        let entitiesComment: Comment = "\(scenario.name) entity 清單：\(expectedNames)"

        // When
        let schema = Schema(versionedSchema: scenario.versionedSchema)
        let entities = schema.entities.sorted { $0.name < $1.name }
        let managedObjectModel = NSManagedObjectModel.makeManagedObjectModel(
            for: scenario.versionedSchema.models
        )

        // Then
        let model = try #require(managedObjectModel, entitiesComment)
        #expect(entities.map(\.name) == expectedNames, entitiesComment)
        #expect(model.entityVersionHashesByName.keys.sorted() == expectedNames, entitiesComment)
        for expected in scenario.expected {
            let comment: Comment = "\(scenario.name) / \(expected.name) 的持久化形狀改變"
            let entity = try #require(entities.first { $0.name == expected.name }, comment)
            let versionHash = try #require(model.entityVersionHashesByName[expected.name], comment)
            let attributes = entity.attributes.sorted { $0.name < $1.name }
                .map(Self.attributeSignature)
                .joined(separator: "\n")
            let actual = EntityShape(
                name: entity.name,
                versionHash: versionHash.map { String(format: "%02x", $0) }.joined(),
                indices: String(describing: entity.indices),
                uniquenessConstraints: String(describing: entity.uniquenessConstraints),
                attributes: attributes
            )
            #expect(actual == expected, comment)
        }
    }
}

// MARK: - Nested Types

extension SchemaShapeGuardTests {

    /// 一個版本的模型型別與獨立擷取的預期形狀
    struct SchemaCase: Sendable {

        /// 失敗訊息使用的版本名稱
        let name: String

        /// 受測的版本化模型定義
        let versionedSchema: any VersionedSchema.Type

        /// 該版本凍結前擷取的全部實體形狀
        let expected: [EntityShape]
    }

    /// 單一實體的持久化形狀，所有內容均與凍結前的字面值比對
    struct EntityShape: Equatable, Sendable {

        /// SwiftData 的實體名稱
        let name: String

        /// 底層模型指紋的兩位小寫十六進位字串
        let versionHash: String

        /// 索引清單的文字描述，包含索引種類與欄位順序
        let indices: String

        /// 唯一性約束清單的文字描述
        let uniquenessConstraints: String

        /// 依名稱排序的屬性描述，每行包含型別、可選性、唯一性、原名與選項
        let attributes: String
    }
}

// MARK: - Private Method

private extension SchemaShapeGuardTests {

    /// 依凍結前擷取字面值的方式描述單一屬性
    ///
    /// - Parameter attribute: 要比對的 SwiftData 屬性
    /// - Returns: 包含名稱、型別、可選性、唯一性、原名與選項的文字
    static func attributeSignature(_ attribute: Schema.Attribute) -> String {
        [
            attribute.name,
            "type=\(String(reflecting: attribute.valueType))",
            "optional=\(attribute.isOptional)",
            "unique=\(attribute.isUnique)",
            "originalName=\(attribute.originalName)",
            "options=\(String(describing: attribute.options))",
        ].joined(separator: "|")
    }
}
