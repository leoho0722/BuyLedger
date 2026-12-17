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

/// 保留版本的持久化形狀測試，鎖住屬性、屬性預設值、索引、唯一性約束與指紋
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
                """,
            defaults: """
                notes|default=""
                statusRaw|default="ongoing"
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
                """,
            defaults: """
                reminderTimestamp|default=1970-01-01 00:00:00 +0000
                """
        ),
        EntityShape(
            name: "CategoryRecord",
            versionHash: "af552522dd8346608f793d13b6a3df9d1679afc003725fc72db94e43267edb4b",
            indices: #"[["binary", "name"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """,
            defaults: ""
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
                """,
            defaults: ""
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
                """,
            defaults: """
                campaignNames|default=[]
                cardlessDeductionAmount|default=0
                cardlessSupplementAmount|default=0
                categories|default=[]
                foreignDomesticShipping|default=0
                isCashOnDelivery|default=false
                mergedSourceIDs|default=[]
                notes|default=""
                orderSource|default=""
                paymentFeeRate|default=0
                paymentMethod|default=""
                paymentReceiptStatus|default="pending"
                photos|default=[]
                verificationStatus|default=""
                """
        ),
        EntityShape(
            name: "OrderSourceRecord",
            versionHash: "030e3ba17bf2656c5278513d523b5625cf8a67c53b6d99899fbc1e8c5b7b5dc9",
            indices: #"[["binary", "name"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """,
            defaults: ""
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
                """,
            defaults: """
                isBankTransfer|default=false
                isCardless|default=false
                isCashOnDelivery|default=false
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
                """,
            defaults: ""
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
                """,
            defaults: ""
        ),
        EntityShape(
            name: "VerificationStatusRecord",
            versionHash: "68e2e21e8df760cb2564105489b87c5ee274cca6c0fda6eb5124dfa52847a55d",
            indices: #"[]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """,
            defaults: ""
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
                """,
            defaults: """
                notes|default=""
                statusRaw|default="ongoing"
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
                """,
            defaults: """
                reminderTimestamp|default=1970-01-01 00:00:00 +0000
                """
        ),
        EntityShape(
            name: "CategoryRecord",
            versionHash: "af552522dd8346608f793d13b6a3df9d1679afc003725fc72db94e43267edb4b",
            indices: #"[["binary", "name"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """,
            defaults: ""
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
                """,
            defaults: ""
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
                """,
            defaults: """
                campaignNames|default=[]
                cardlessDeductionAmount|default=0
                cardlessSupplementAmount|default=0
                categories|default=[]
                foreignDomesticShipping|default=0
                isCashOnDelivery|default=false
                mergedSourceIDs|default=[]
                notes|default=""
                orderSource|default=""
                paymentFeeRate|default=0
                paymentMethod|default=""
                paymentReceiptStatus|default="pending"
                photos|default=[]
                reconciliationStatus|default=""
                """
        ),
        EntityShape(
            name: "OrderSourceRecord",
            versionHash: "030e3ba17bf2656c5278513d523b5625cf8a67c53b6d99899fbc1e8c5b7b5dc9",
            indices: #"[["binary", "name"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """,
            defaults: ""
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
                """,
            defaults: """
                isBankTransfer|default=false
                isCardless|default=false
                isCashOnDelivery|default=false
                """
        ),
        EntityShape(
            name: "ReconciliationStatusRecord",
            versionHash: "f001aad7434b76948ad6117ca975b494d4f4d3146c30411fa10604681f9d9b72",
            indices: #"[["binary", "name"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """,
            defaults: ""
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
                """,
            defaults: ""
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
                """,
            defaults: ""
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
                """,
            defaults: """
                notes|default=""
                statusRaw|default="ongoing"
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
                """,
            defaults: """
                reminderTimestamp|default=1970-01-01 00:00:00 +0000
                """
        ),
        EntityShape(
            name: "CategoryRecord",
            versionHash: "af552522dd8346608f793d13b6a3df9d1679afc003725fc72db94e43267edb4b",
            indices: #"[["binary", "name"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """,
            defaults: ""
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
                """,
            defaults: ""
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
                """,
            defaults: """
                campaignNames|default=[]
                cardlessDeductionAmount|default=0
                cardlessSupplementAmount|default=0
                categories|default=[]
                foreignDomesticShipping|default=0
                isCashOnDelivery|default=false
                mergedSourceIDs|default=[]
                notes|default=""
                orderSource|default=""
                paymentFeeRate|default=0
                paymentMethod|default=""
                paymentReceiptStatus|default="pending"
                photos|default=[]
                reconciliationStatus|default=""
                """
        ),
        EntityShape(
            name: "OrderSourceRecord",
            versionHash: "030e3ba17bf2656c5278513d523b5625cf8a67c53b6d99899fbc1e8c5b7b5dc9",
            indices: #"[["binary", "name"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """,
            defaults: ""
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
                """,
            defaults: """
                isBankTransfer|default=false
                isCardless|default=false
                isCashOnDelivery|default=false
                """
        ),
        EntityShape(
            name: "ReconciliationStatusRecord",
            versionHash: "f001aad7434b76948ad6117ca975b494d4f4d3146c30411fa10604681f9d9b72",
            indices: #"[["binary", "name"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """,
            defaults: ""
        ),
    ]

    /// V18 成為 target 時擷取的實體形狀字面值，凍結模型時不得修改
    private static let expectedV18: [EntityShape] = [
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
                """,
            defaults: """
                notes|default=""
                statusRaw|default="ongoing"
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
                """,
            defaults: """
                reminderTimestamp|default=1970-01-01 00:00:00 +0000
                """
        ),
        EntityShape(
            name: "CategoryRecord",
            versionHash: "af552522dd8346608f793d13b6a3df9d1679afc003725fc72db94e43267edb4b",
            indices: #"[["binary", "name"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """,
            defaults: ""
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
                """,
            defaults: ""
        ),
        EntityShape(
            name: "FeeItemRecord",
            versionHash: "53dad37f258204a5c2ac423d31a87a5de72c0bd82544e33b6019f27df65db8fe",
            indices: #"[["binary", "name"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                appliesToNewOrders|type=Swift.Bool|optional=false|unique=false|originalName=|\
                options=[]
                calculation|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                defaultValue|type=__C.NSDecimal|optional=false|unique=false|originalName=|\
                options=[]
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                rateBase|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                rounding|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """,
            defaults: ""
        ),
        EntityShape(
            name: "OrderRecord",
            versionHash: "7bd0ffec6aa4c65a35ee42afd3bf00bcf7275773e75506dcd958d8a3a9805f57",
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
                feeEntries|type=Swift.Array<BuyLedger.PersistedFeeEntry>|optional=false|\
                unique=false|originalName=|options=[]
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
                """,
            defaults: """
                campaignNames|default=[]
                cardlessDeductionAmount|default=0
                cardlessSupplementAmount|default=0
                categories|default=[]
                feeEntries|default=[]
                foreignDomesticShipping|default=0
                isCashOnDelivery|default=false
                mergedSourceIDs|default=[]
                notes|default=""
                orderSource|default=""
                paymentFeeRate|default=0
                paymentMethod|default=""
                paymentReceiptStatus|default="pending"
                photos|default=[]
                reconciliationStatus|default=""
                """
        ),
        EntityShape(
            name: "OrderSourceRecord",
            versionHash: "468f6ff0d7d014790339f4725d9fd9b2da5815f9e18b1a3da6f6d673eb13d80d",
            indices: #"[["binary", "name"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                acceptedPaymentMethods|type=Swift.Array<BuyLedger.PersistedAcceptedPaymentMethod>|\
                optional=false|unique=false|originalName=|options=[]
                fees|type=Swift.Array<BuyLedger.PersistedFeeItemValue>|optional=false|unique=false|\
                originalName=|options=[]
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """,
            defaults: """
                acceptedPaymentMethods|default=[]
                fees|default=[]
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
                """,
            defaults: """
                isBankTransfer|default=false
                isCardless|default=false
                isCashOnDelivery|default=false
                """
        ),
        EntityShape(
            name: "ReconciliationStatusRecord",
            versionHash: "f001aad7434b76948ad6117ca975b494d4f4d3146c30411fa10604681f9d9b72",
            indices: #"[["binary", "name"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """,
            defaults: ""
        ),
    ]

    /// V19 成為 target 時擷取的實體形狀字面值，凍結模型時不得修改
    private static let expectedV19: [EntityShape] = [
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
                """,
            defaults: """
                notes|default=""
                statusRaw|default="ongoing"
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
                """,
            defaults: """
                reminderTimestamp|default=1970-01-01 00:00:00 +0000
                """
        ),
        EntityShape(
            name: "CategoryRecord",
            versionHash: "af552522dd8346608f793d13b6a3df9d1679afc003725fc72db94e43267edb4b",
            indices: #"[["binary", "name"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """,
            defaults: ""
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
                """,
            defaults: ""
        ),
        EntityShape(
            name: "FeeItemRecord",
            versionHash: "53dad37f258204a5c2ac423d31a87a5de72c0bd82544e33b6019f27df65db8fe",
            indices: #"[["binary", "name"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                appliesToNewOrders|type=Swift.Bool|optional=false|unique=false|originalName=|\
                options=[]
                calculation|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                defaultValue|type=__C.NSDecimal|optional=false|unique=false|originalName=|\
                options=[]
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                rateBase|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                rounding|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """,
            defaults: ""
        ),
        EntityShape(
            name: "OrderRecord",
            versionHash: "50ab94295fdf5dd7299bd2921333ec26749fc8b4d9ac3834b6e09195ea8162e1",
            indices: #"[["binary", "id"], ["binary", "date"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                campaignNames|type=Swift.Array<Swift.String>|optional=false|unique=false|\
                originalName=|options=[transformable with Optional("NSSecureUnarchiveFromData")]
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
                feeEntries|type=Swift.Array<BuyLedger.PersistedFeeEntry>|optional=false|\
                unique=false|originalName=|options=[]
                foreignDomesticShipping|type=__C.NSDecimal|optional=false|unique=false|\
                originalName=|options=[]
                id|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                internationalShipping|type=__C.NSDecimal|optional=false|unique=false|originalName=|\
                options=[]
                itemCost|type=__C.NSDecimal|optional=false|unique=false|originalName=|options=[]
                items|type=Swift.Array<BuyLedger.LedgerOrderItem>|optional=false|unique=false|\
                originalName=|options=[]
                mergedSourceIDs|type=Swift.Array<Swift.String>|optional=false|unique=false|\
                originalName=|options=[transformable with Optional("NSSecureUnarchiveFromData")]
                notes|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                orderSource|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                paymentMethod|type=Swift.String|optional=false|unique=false|originalName=|\
                options=[]
                paymentReceiptStatus|type=Swift.String|optional=false|unique=false|originalName=|\
                options=[]
                photos|type=Swift.Array<Foundation.Data>|optional=false|unique=false|originalName=|\
                options=[transformable with Optional("NSSecureUnarchiveFromData")]
                reconciliationStatus|type=Swift.String|optional=false|unique=false|\
                originalName=verificationStatus|options=[]
                status|type=BuyLedger.OrderStatus|optional=false|unique=false|originalName=|\
                options=[]
                """,
            defaults: """
                campaignNames|default=[]
                cardlessDeductionAmount|default=0
                cardlessSupplementAmount|default=0
                categories|default=[]
                feeEntries|default=[]
                foreignDomesticShipping|default=0
                mergedSourceIDs|default=[]
                notes|default=""
                orderSource|default=""
                paymentMethod|default=""
                paymentReceiptStatus|default="pending"
                photos|default=[]
                reconciliationStatus|default=""
                """
        ),
        EntityShape(
            name: "OrderSourceRecord",
            versionHash: "468f6ff0d7d014790339f4725d9fd9b2da5815f9e18b1a3da6f6d673eb13d80d",
            indices: #"[["binary", "name"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                acceptedPaymentMethods|type=Swift.Array<BuyLedger.PersistedAcceptedPaymentMethod>|\
                optional=false|unique=false|originalName=|options=[]
                fees|type=Swift.Array<BuyLedger.PersistedFeeItemValue>|optional=false|unique=false|\
                originalName=|options=[]
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """,
            defaults: """
                acceptedPaymentMethods|default=[]
                fees|default=[]
                """
        ),
        EntityShape(
            name: "PaymentMethodRecord",
            versionHash: "b12ee51768f33c55b2c374bf129aa86b1cc9c33070a310157000131f185c320d",
            indices: #"[["binary", "name"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                isBankTransfer|type=Swift.Bool|optional=false|unique=false|originalName=|\
                options=[]
                isCardless|type=Swift.Bool|optional=false|unique=false|originalName=|options=[]
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """,
            defaults: """
                isBankTransfer|default=false
                isCardless|default=false
                """
        ),
        EntityShape(
            name: "ReconciliationStatusRecord",
            versionHash: "f001aad7434b76948ad6117ca975b494d4f4d3146c30411fa10604681f9d9b72",
            indices: #"[["binary", "name"]]"#,
            uniquenessConstraints: #"[]"#,
            attributes: """
                name|type=Swift.String|optional=false|unique=false|originalName=|options=[]
                """,
            defaults: ""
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
        SchemaCase(name: "V18", versionedSchema: BuyLedgerSchemaV18.self, expected: expectedV18),
        SchemaCase(name: "V19", versionedSchema: BuyLedgerSchemaV19.self, expected: expectedV19),
    ])
    func schema_保留版本_形狀與凍結前字面值相同(scenario: SchemaCase) throws {
        // Given
        let expectedNames = scenario.expected.map(\.name)
        let entitiesComment: Comment = "\(scenario.name) entity 清單：\(expectedNames)"

        // When
        let schema = Schema(versionedSchema: scenario.versionedSchema)
        let entities = schema.entities.sorted { lhs, rhs in
            lhs.name < rhs.name
        }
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
            let actual = shape(of: entity, versionHash: versionHash)
            #expect(actual == expected, comment)
        }
    }

    /// 驗證遷移計畫的每個版本都印出實體形狀字面值，供新增版本時貼進本檔；預設停用
    ///
    /// - Throws: 無法建立底層模型或缺少實體指紋時由 `#require` 丟出錯誤
    /// - Note: 新增版本時暫時移除 `.disabled` 執行，複製新版本的輸出補成字面值後還原；
    ///   既有版本的字面值不改
    @Test(.disabled("新增版本時暫時啟用以印出字面值，印完後還原"))
    func printShapes_遷移計畫的每個版本_印出形狀字面值() throws {
        // Given
        let versionedSchemas = BuyLedgerMigrationPlan.schemas
        let versionedShapes = try versionedSchemas.map { versionedSchema in
            let managedObjectModel = NSManagedObjectModel.makeManagedObjectModel(
                for: versionedSchema.models
            )
            let model = try #require(managedObjectModel)
            let entities = Schema(versionedSchema: versionedSchema).entities
                .sorted { lhs, rhs in
                    lhs.name < rhs.name
                }
            let shapes = try entities.map { entity in
                let versionHash = try #require(model.entityVersionHashesByName[entity.name])
                return shape(of: entity, versionHash: versionHash)
            }
            return (versionIdentifier: versionedSchema.versionIdentifier, shapes: shapes)
        }

        // When
        var output = ""
        for versionedShape in versionedShapes {
            output += "// \(versionedShape.versionIdentifier)\n"
            for shape in versionedShape.shapes {
                let attributesLiteral = multilineLiteral(shape.attributes)
                let defaultsLiteral = shape.defaults.isEmpty
                    ? #""""#
                    : multilineLiteral(shape.defaults)
                output += """
                        EntityShape(
                            name: "\(shape.name)",
                            versionHash: "\(shape.versionHash)",
                            indices: #"\(shape.indices)"#,
                            uniquenessConstraints: #"\(shape.uniquenessConstraints)"#,
                            attributes: \(attributesLiteral),
                            defaults: \(defaultsLiteral)
                        ),

                """
            }
            output += "\n"
        }
        print(output)

        // Then
        #expect(!output.isEmpty)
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

        /// 依名稱排序、只列出有預設值的屬性，每行為屬性名稱與預設值；沒有任何預設值時為空字串
        let defaults: String
    }
}

// MARK: - Private Method

private extension SchemaShapeGuardTests {

    /// 組出單一實體的持久化形狀，與凍結前擷取的字面值比對
    ///
    /// - Parameters:
    ///   - entity: SwiftData 的實體
    ///   - versionHash: 底層模型指紋的位元組
    /// - Returns: 包含名稱、指紋、索引、唯一性約束、屬性與預設值的形狀
    func shape(of entity: Schema.Entity, versionHash: Data) -> EntityShape {
        EntityShape(
            name: entity.name,
            versionHash: versionHash.map { String(format: "%02x", $0) }.joined(),
            indices: String(describing: entity.indices),
            uniquenessConstraints: String(describing: entity.uniquenessConstraints),
            attributes: entity.attributes
                .sorted { lhs, rhs in
                    lhs.name < rhs.name
                }
                .map { attribute in
                    [
                        attribute.name,
                        "type=\(String(reflecting: attribute.valueType))",
                        "optional=\(attribute.isOptional)",
                        "unique=\(attribute.isUnique)",
                        "originalName=\(attribute.originalName)",
                        "options=\(String(describing: attribute.options))",
                    ].joined(separator: "|")
                }
                .joined(separator: "\n"),
            defaults: entity.attributes
                .sorted { lhs, rhs in
                    lhs.name < rhs.name
                }
                .compactMap { attribute in
                    attribute.defaultValue
                        .map {
                            String(reflecting: $0)
                        }
                        .flatMap {
                            $0 == "nil" ? nil : "\(attribute.name)|default=\($0)"
                        }
                }
                .joined(separator: "\n")
        )
    }

    /// 把多行文字寫成縮排 16 格的多行字串字面值，單行超過 100 字元時在 `|` 後以 `\` 接續
    ///
    /// - Parameter text: 要寫成字面值的多行文字
    /// - Returns: 含開頭 `"""` 與結尾 `"""` 的多行字串原始碼
    func multilineLiteral(_ text: String) -> String {
        let indent = String(repeating: " ", count: 16)
        var rows: [String] = []
        for line in text.split(separator: "\n", omittingEmptySubsequences: false) {
            var current = ""
            for token in line.split(separator: "|", omittingEmptySubsequences: false) {
                let candidate = current.isEmpty ? String(token) : "\(current)|\(token)"
                if !current.isEmpty, indent.count + candidate.count + 2 > 100 {
                    rows.append("\(indent)\(current)|\\")
                    current = String(token)
                } else {
                    current = candidate
                }
            }
            rows.append("\(indent)\(current)")
        }
        return "\"\"\"\n\(rows.joined(separator: "\n"))\n\(indent)\"\"\""
    }
}
