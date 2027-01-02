//
//  ServiceOwnershipRules.swift
//  BuyLedgerTests
//
//  Created by Leo Ho on 2026/10/16.
//

import Foundation

/// 服務擁有權的規則集合，收集服務宣告後檢查跨功能引用
struct ServiceOwnershipRules {

    // MARK: - Properties

    /// 已清空非程式碼文字的原始碼
    let files: [ServiceOwnershipModels.SourceFile]
}

// MARK: - Internal Method

extension ServiceOwnershipRules {

    /// 收集宣告在檔案最外層、名稱以 `Service` 結尾的型別
    ///
    /// - Returns: 依宣告檔與型別名稱排序的服務清單
    func collectedServices() -> [ServiceOwnershipModels.ServiceDeclaration] {
        var services: [ServiceOwnershipModels.ServiceDeclaration] = []
        for file in files {
            let declarations = SwiftSourceMatching().matches(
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
                        owner: featureOwner(of: file.path)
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
    /// - Parameter services: 依宣告檔收集的服務清單
    /// - Returns: 含引用檔案、行號與服務型別名稱的違規
    func foreignReferences(
        to services: [ServiceOwnershipModels.ServiceDeclaration]
    ) -> [ServiceOwnershipModels.ReferenceViolation] {
        var violations: [ServiceOwnershipModels.ReferenceViolation] = []
        for file in files {
            guard let feature = featureOwner(of: file.path) else {
                continue
            }
            let matches = SwiftSourceMatching().matches(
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
}

// MARK: - Private Method

private extension ServiceOwnershipRules {

    /// 取得正式原始碼相對路徑所屬的功能名稱，Core 與 App 組合根為共用
    ///
    /// - Parameter path: App 根目錄下的相對路徑
    /// - Returns: Features 的第一層功能名稱，其他目錄為 `nil`
    func featureOwner(of path: String) -> String? {
        let components = path.split(separator: "/")
        guard components.count >= 3, components[0] == "Features" else {
            return nil
        }
        return String(components[1])
    }
}
