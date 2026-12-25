//
//  ServiceOwnershipRules.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/16.
//

import Foundation

/// 服務擁有權的規則集合，收集服務宣告後檢查跨功能引用與資料庫服務數量
enum ServiceOwnershipRules {}

// MARK: - Internal Method

extension ServiceOwnershipRules {

    /// 收集宣告在檔案最外層、名稱以 `Service` 結尾的型別
    ///
    /// - Parameter files: 已清空非程式碼文字的原始碼
    /// - Returns: 依宣告檔與型別名稱排序的服務清單
    static func collectedServices(
        in files: [ServiceOwnershipModels.SourceFile]
    ) -> [ServiceOwnershipModels.ServiceDeclaration] {
        var services: [ServiceOwnershipModels.ServiceDeclaration] = []
        for file in files {
            let declarations = DependencyConventionMatching.matches(
                #"\b(?:struct|class|actor)\s+(\w+Service)\b"#,
                in: file.contents
            )
            for declaration in declarations {
                // 只認最外層的宣告，避免收集巢狀在其他型別內的同名型別
                let depth = file.contents[..<declaration.range.lowerBound]
                    .reduce(0) { depth, character in
                        depth + (character == "{" ? 1 : 0) - (character == "}" ? 1 : 0)
                    }
                guard depth == 0, let typeName = declaration.captures.first.flatMap({ $0 }) else {
                    continue
                }
                services.append(
                    ServiceOwnershipModels.ServiceDeclaration(
                        typeName: typeName,
                        file: file.path,
                        owner: featureOwner(of: file.path),
                        isDatabaseBacked: isDatabaseBacked(typeName, declaredIn: file, among: files)
                    )
                )
            }
        }
        return services.sorted { first, second in
            (first.file, first.typeName) < (second.file, second.typeName)
        }
    }

    /// 找出使用其他功能服務型別的位置，App 組裝根與共用服務不受限制
    ///
    /// - Parameters:
    ///   - files: 已清空非程式碼文字的原始碼
    ///   - services: 依宣告檔收集的服務清單
    /// - Returns: 含引用檔案、行號與服務型別名稱的違規
    static func foreignReferences(
        in files: [ServiceOwnershipModels.SourceFile],
        services: [ServiceOwnershipModels.ServiceDeclaration]
    ) -> [ServiceOwnershipModels.ReferenceViolation] {
        var violations: [ServiceOwnershipModels.ReferenceViolation] = []
        for file in files {
            guard let feature = featureOwner(of: file.path) else {
                continue
            }
            let matches = DependencyConventionMatching.matches(
                #"\b(\w+Service)\b"#,
                in: file.contents
            )
            for match in matches {
                guard let typeName = match.captures.first.flatMap({ $0 }),
                      let service = services.first(where: { $0.typeName == typeName }),
                      let owner = service.owner,
                      owner != feature else {
                    continue
                }
                let line = file.contents[..<match.range.lowerBound].filter(\.isNewline).count + 1
                violations.append(
                    ServiceOwnershipModels.ReferenceViolation(
                        file: file.path,
                        line: line,
                        service: typeName
                    )
                )
            }
        }
        return violations.sorted { first, second in
            (first.file, first.line, first.service) < (second.file, second.line, second.service)
        }
    }

    /// 找出同一功能 Data 目錄內重複的資料庫服務型別，系統服務與共用目錄不計入
    ///
    /// - Parameter services: 依宣告檔收集的服務清單
    /// - Returns: 同一功能超過一個資料庫服務時的功能與型別名稱
    static func duplicateDatabaseServices(
        in services: [ServiceOwnershipModels.ServiceDeclaration]
    ) -> [ServiceOwnershipModels.DatabaseViolation] {
        var byFeature: [String: Set<String>] = [:]
        for service in services where service.isDatabaseBacked {
            let components = service.file.split(separator: "/")
            guard let owner = service.owner,
                  components.count >= 4,
                  components[2] == "Data" else {
                continue
            }
            byFeature[owner, default: []].insert(service.typeName)
        }
        return byFeature.keys.sorted().compactMap { feature in
            let names = byFeature[feature, default: []].sorted()
            guard names.count > 1 else {
                return nil
            }
            return ServiceOwnershipModels.DatabaseViolation(feature: feature, services: names)
        }
    }
}

// MARK: - Private Method

private extension ServiceOwnershipRules {

    /// 判斷服務是否以資料庫為下層
    ///
    /// - Parameters:
    ///   - typeName: 服務的型別名稱
    ///   - declarationFile: 服務的宣告檔
    ///   - files: 已清空非程式碼文字的原始碼
    /// - Returns: 宣告檔，或同一功能中名為 `型別+用途.swift` 的擴充檔使用資料庫型別時為 `true`
    static func isDatabaseBacked(
        _ typeName: String,
        declaredIn declarationFile: ServiceOwnershipModels.SourceFile,
        among files: [ServiceOwnershipModels.SourceFile]
    ) -> Bool {
        let owner = featureOwner(of: declarationFile.path)
        let extensionFiles = files.filter { file in
            let filename = file.path.split(separator: "/").last ?? ""
            return filename.hasPrefix("\(typeName)+") && featureOwner(of: file.path) == owner
        }
        return ([declarationFile] + extensionFiles).contains { file in
            !DependencyConventionMatching.matches(
                #"\bBuyLedgerDatabase(?:Protocol)?\b"#,
                in: file.contents
            ).isEmpty
        }
    }

    /// 取得正式原始碼相對路徑所屬的功能名稱，Core 與 App 組合根為共用
    ///
    /// - Parameter path: App 根目錄下的相對路徑
    /// - Returns: Features 的第一層功能名稱，其他目錄為 `nil`
    static func featureOwner(of path: String) -> String? {
        let components = path.split(separator: "/")
        guard components.count >= 3, components[0] == "Features" else {
            return nil
        }
        return String(components[1])
    }
}
