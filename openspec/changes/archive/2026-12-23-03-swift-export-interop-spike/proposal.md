## Summary

以可重跑的測試驗證 Swift Export 官方文件沒寫明、但後續階段會依賴的互通行為，把結果寫成 `swift-export-interop` 規格、`shared/` 的協作規則與自動檢查，並修正 Kotlin 2.5.0 不會釋放跨語言物件的問題，作為 Phase 2 與 Phase 4 開工的閘門。

## Motivation

計畫把 iOS 互通押在 Swift Export (Kotlin 2.5.0 的 Beta)，但例外怎麼跨界、取消會不會傳到另一端、Swift 能否用 `async` 實作 `suspend` 成員、物件會不會釋放等行為，官方文件沒有寫明。這些答案決定：

- `06` 的匯入怎麼接住錯誤與取消；
- `09` 的共用 Store 怎麼交出狀態與一次性輸出，取消要不要靠明確的 `close()`；
- `05` 至 `12` 的照片怎麼跨界，`09` 至 `13` 由 Swift 實作的平台介面用什麼形式，`07` 起 Swift 6 的 `@Sendable` 閉包怎麼捕捉 Kotlin 物件；
- 是否要退回 Objective-C 匯出 (計畫的備案)。

`kmp-migration-governance` 規格已把「互通驗證結果已記錄」列為 Phase 2 與 Phase 4 的進場條件。

資料安全條件：本 change 只新增驗證用的 Kotlin 模組、測試與檢查，驗證模組只在 Debug 建置連結，Release (TestFlight) 不包含；不讀寫任何資料。回退方式：revert 本 change 的 PR。

## Proposed Solution

- 新增 Gradle 模組 `:interop-probe`，只放驗證用的型別與實作；`:bridge` 只在 Debug 建置依賴它並加入進入點，走法與之後的 `:data`、`:capabilities`、`:presentation` 相同。
- `SwiftExportCoroutineTests`、`SwiftExportPlatformTests`、`SwiftExportValueTests` 與 `SwiftExportLifetimeTests` 逐項驗證例外、取消、執行緒、`Sendable`、`StateFlow`、Swift 實作 Kotlin 介面、Swift 往 Kotlin 的串流、物件釋放、型別對應、字串來回，以及二進位內容與大集合的傳遞成本。會讓行程終止的行為以手動實驗確認。
- 建置時修正 Kotlin 2.5.0 產生的標頭檔 (KT-90382)，讓跨語言的物件用完後釋放；Kotlin 自己修正後，建置會失敗並提醒刪除。
- 依結果定下邊界規則，並把能自動檢查的交給建置與測試：Kotlin 陣列與 `SharedFlow`、短名稱與 App 型別相撞、沒有測試呼叫的進入點與方法。
- 查證 Swift package 產生方式與 Android App 的 composite build，結論分別寫進本 change 與 `14`。
- App 體積由 `04-kmp-domain-parity` 在 2.6.0 上傳後量測，補進本 change 建立的結果表。

## Non-Goals (optional)

寫在 design.md 的 Goals / Non-Goals。

## Impact

- Affected specs: `swift-export-interop` (新)、`kmp-shared-module` (修改：介面檢查擋下的型別與摘要的內容)
- Affected code:
  - Modified: `shared/settings.gradle.kts`、`shared/gradle/libs.versions.toml`、`shared/bridge/build.gradle.kts`、`shared/bridge/api/BuyLedgerShared.swift-api.txt`、`shared/build-logic/`、`apps/ios/scripts/embed-kotlin-shared.sh`、`shared/README.md`、`shared/CLAUDE.md`、`apps/ios/CLAUDE.md`、`.github/workflows/ci.yml` (時限)
  - New: `shared/interop-probe/`、`shared/bridge/src/iosDebugMain/`、`apps/ios/BuyLedgerTests/SharedBridge/` 的互通測試、`apps/ios/BuyLedgerTests/Guards/` 的介面守門測試
  - Removed: 無
