---
name: swiftdata-schema-migration
description: BuyLedger SwiftData schema 版本升級標準流程。執行 schema 變更前 invoke，取得新增版本的逐步操作指引。決策規則 (lightweight vs custom、floor 限制) 見 .claude/rules/ios-data-layer.md「Schema 與遷移」。
---

BuyLedger SwiftData schema 升級的逐步操作指引。決策規則 (何時用 lightweight、何時用 custom、移除舊版的前提) 在 `.claude/rules/ios-data-layer.md` 的「Schema 與遷移」，請先確認已閱讀。

## 前置確認

執行前先確認：

- **加欄位／加表** → `.lightweight` migration (新增帶 default 的欄位或全新 model)。欄位改名以 `@Attribute(originalName:)` 保持 lightweight 映射，前提與限制見規則檔「改欄位名」。
- **改既有欄位型別、改 `@Model` 類別名 (要搬移既有值)** → 新舊形式先在一個並存版本共存，值留在資料庫內搬移：決策見規則檔「改既有欄位型別」「改 `@Model` 類別名」與「搬移既有值」，操作與驗收見下方「需要搬移值時」。
- **丟棄整個 entity (新版 `models` 清單完全不再列出該型別)** → 同樣 `.lightweight`：Core Data 原生支援丟棄零列 entity；若該型別在丟棄前並非零列，須另補落地 store 遷移測試證明資料保存或可接受的處置。**每個仍引用該型別的保留版本都要各自凍結一份 shadow**，不是只凍前一版；新版的 `models` 清單直接省略該型別。shadow 的 doc comment 寫明只供遷移使用、runtime 不讀寫，不得保留描述已移除機制的舊敘述。現存 V16 → V17 移除兩張恆空同步表 (`SyncMeta`／`SyncQueueItem`) 採用此作法：只有 floor V16 引用這兩型，所以只有 V16 保留這兩個同步實體的 shadow，V17 的 `models` 不含這兩型。
- **新版本的形狀不可與任何保留版本完全相同** (例如刪表或還原欄位後回到更早版本的形狀)：staged migration 以 model checksum 辨識版本，會丟 `Duplicate version checksums across stages detected`。撞形狀時維持現有版本 (留下空表) 或改用其他做法。
- **移除欄位，且遷移時要讀被移除的欄位** (如補救未完成的回填) → `.custom` migration：`willMigrate` 時 context 仍是上一版形狀，這類工作放這裡，`didMigrate` 時欄位已移除；讀寫被移除欄位的遷移專用 Records 改引用上一版凍結的 shadow (`BuyLedgerSchemaV18.OrderRecord` 等)。現存 V18 → V19 移除 `OrderRecord` 與 `PaymentMethodRecord` 的欄位採用此作法。不需要讀舊欄位的單純移除沒有實測，先以落地 store 遷移測試判定 `.lightweight` 是否足夠。

schema 定義全部在 `Core/Persistence/Database/BuyLedgerSchema.swift`。動手前先讀此檔確認當前 floor 與 target 版本號，並以檔內既有宣告為準。

## 升版流程 (設新版為 VN、上一版為 VM)

VN / VM 為佔位符：N 是新版號、M 是上一版號 (M = N - 1)，撰寫時請代入實際數字。

**步驟 1**：新增新版 schema enum

```swift
enum BuyLedgerSchemaVN: VersionedSchema {

    // MARK: - Properties

    /// 版本識別
    static var versionIdentifier: Schema.Version {
        Schema.Version(N, 0, 0)
    }

    /// 此版本使用的 SwiftData model，全部引用 top-level 型別
    static var models: [any PersistentModel.Type] {
        [OrderRecord.self, /* 其餘所有 top-level @Model */]
    }
}
```

**步驟 2**：把上一版 (VM) 的受影響 `@Model` 凍結為 shadow 型別

在 `BuyLedgerSchemaVM` enum 內部新增 `@Model` shadow，保住 attribute fingerprint：

```swift
enum BuyLedgerSchemaVM: VersionedSchema {
    // ... 既有內容 ...

    @Model
    final class OrderRecord {
        // 完整複製 VM 當時的所有屬性，不增不減
    }
}
```

> - 受影響的 top-level 型別被多個保留版本引用時 (沒改過形狀的型別會由多個版本共用 top-level)，每個引用它的保留版本 (含 floor) 各自凍結一份 shadow，不只 VM。各版本引用的是 shadow 還是 top-level 看 `BuyLedgerSchema.swift` 各版本的 `models`：`SchemaShapeGuardTests` 的字面值在兩者形狀相同時一樣，分不出來。
> - 凍結後檢查在該版本 context 內執行的遷移程式 (`BuyLedgerMigrationPlan.stages` 的 closure 與 `Core/Persistence/Database/` 的遷移專用 Records，如 `FeeBackfillRecords`)，對該型別的引用改成該版本的 shadow：只用到型別名稱的引用 (`FetchDescriptor<X>`、`X(name:)`) 改形狀後照樣編得過，形狀守門也不檢查這裡。
> - 若該版本同時改動多個 `@Model` 型別，每個受影響型別都要各自凍結一份 shadow，不只 `OrderRecord`。
> - 「完整複製」包含屬性預設值、`#Index`、`#Unique` 與 `@Attribute` 選項 (例如 `originalName`)：漏抄會改變指紋或讓 `SchemaShapeGuardTests` 的形狀比對轉紅。屬性預設值不在指紋內，由 `SchemaShapeGuardTests` 的 `defaults` 字面值比對。
> - shadow 的 init 以原始值建立，不接 domain 型別 (不寫 `init(order: LedgerOrder)`)：domain 型別之後增刪欄位時，凍結的 shadow 不必跟著改。

**步驟 3**：在 `BuyLedgerMigrationPlan` 加入新版與遷移階段

`BuyLedgerMigrationPlan` 是無 case 的 `enum`，stage 直接以 inline literal 寫在 `stages` 陣列內，不另立 named constant：

```swift
enum BuyLedgerMigrationPlan: SchemaMigrationPlan {

    // MARK: - Properties

    static var schemas: [any VersionedSchema.Type] {
        [
            // ... 既有版本 ...
            BuyLedgerSchemaVN.self,   // ← 新增
        ]
    }

    static var stages: [MigrationStage] {
        [
            // ... 既有 stages ...
            // ↓ 新增；若是 .custom，改用 .custom(fromVersion:toVersion:willMigrate:didMigrate:)
            .lightweight(fromVersion: BuyLedgerSchemaVM.self, toVersion: BuyLedgerSchemaVN.self),
        ]
    }
}
```

**步驟 4**：更新 `PersistenceContainer.make` 的 schema 指向

```swift
nonisolated static func make(...) throws -> ModelContainer {
    let schema = Schema(versionedSchema: BuyLedgerSchemaVN.self)  // ← 改到最新版
    // ...
}
```

**步驟 5**：補 `SchemaShapeGuardTests` 的字面值

`BuyLedgerTests/Core/Persistence/SchemaShapeGuardTests.swift` 以字面值鎖住每個保留版本的屬性、索引、唯一性約束與 `entityVersionHashesByName`：

- 在改 top-level 型別**之前**，以暫時的測試印出 VN 新增前 target (VM) 的形狀，確認與既有 VM 字面值相同；凍結 VM shadow 後再跑一次守門，VM 的字面值必須不變。
- 為 VN 新增一組字面值 (取自完成後的 VN)，並把 VN 加進參數化測試的版本清單。
- 既有版本的字面值不改：守門轉紅代表該版本指紋變了，改回原形狀或補凍結 shadow。

## 需要搬移值時 (改 entity 名、改欄位表示方式)

值全程留在資料庫，新舊形式先在一個並存版本共存。決策規則 (並存版本的編號與發版條件、各類改動的寫法) 見規則檔「Schema 與遷移」，此處只列對上方步驟的差異與驗收：

- 並存版本 VN 照步驟 1 至 5 新增，`models` 同時列新舊形式 (新 entity，或新名稱的新欄位與舊欄位)，凍結的 shadow 與形狀字面值照常補。
- 離開並存版本的階段 (VN → 下一版) 用 `.custom`：`willMigrate` 只補新形式缺的部分、`save()`；entity 改名再確認新 entity 已持有舊列的值後刪舊列。下一版的 `models` 不再列舊形式。
- 進入 VN 的階段 (VM → VN) 是否也回填，以及離開階段怎麼判定「搬移未完成」，依規則檔「搬移既有值」的發版條件決定。
- 驗收 (沒有實例的寫法尤其要補齊)：
  - VM 到 target 的落地 store 遷移測試，舊形式要有資料，並斷言新形式的值，不只驗「開得起來」。
  - 中斷狀態至少三種：還沒搬、搬完沒刪舊、搬一半；以只到 VN、拿掉補值的測試專用計畫造出 (比照 `SchemaMigrationTests` 的 `MigrationPlanV18WithoutBackfill`)，再以完整計畫開啟。
  - 補缺的比對鍵與同名重複列的處置 (資料表沒有唯一性約束) 先寫進該 change 的規格。

## 完成後核對

- `BuyLedgerSchemaVN.models` 是否正確列出所有 top-level `@Model`
- `SchemaShapeGuardTests` 是否通過，既有版本的字面值未改、VN 已補一組
- 舊版 shadow 的屬性清單是否與升版前的 top-level 定義一致
- 若該版本改動多個型別，每個受影響型別是否都各自凍結了 shadow
- 若本次升版丟棄了某個 entity，是否每個仍引用該型別的保留版本都已各自凍結 shadow (不只前一版)，且新版 `models` 已不再列出該型別
- 若本次搬移了既有值：並存版本是否同時持有新舊形式、搬值的寫入是否只補缺，離開並存版本的階段是否在移除舊形式前先補缺，且沒有任何值經由記憶體暫存
- `PersistenceContainer.make` 的 schema 是否已指向新版
- Preview / 單元測試 / snapshot 用的 in-memory container 是否需要同步更新：`grep -rn 'BuyLedgerSchemaV' apps/ios/BuyLedgerTests` 逐一確認寫死版本的容器是刻意綁定某版本還是過時，過時的改用 `BuyLedgerMigrationPlan.schemas.last` 這類不寫版本號的寫法
- 既有遷移測試是否跟著升版：只能在 VM 驗的測試 (如 VM 的回填與補救) 以只到 VM 的測試專用計畫 (`MigrationPlanThrough<VM>`) 留在 VM 並改讀 VM shadow；floor 到 target、全新 store、bootstrap 重開的測試改到 VN 並改名
- 新增的測試專用計畫是否已加進 `SchemaMigrationTests` 的 `schemas_測試專用遷移計畫_最後版本為名稱指的版本且階段數比版本數少一(scenario:)` 參數清單：沒加的計畫前綴取錯也不會轉紅
