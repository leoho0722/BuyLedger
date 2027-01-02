# BuyLedger

為個人代購業務而生的帳本 App，支援 Apple 平台 (iOS、iPadOS)。

<details open>
  <summary>📱&nbsp; <b>iOS</b></summary>
  <br>
  <p align="center"><img src="assets/ios-intro.png" alt="BuyLedger 於 iOS 的總覽頁" height="620"></p>
</details>

<details>
  <summary>📲&nbsp; <b>iPadOS</b></summary>
  <br>
  <p align="center"><img src="assets/ipados-intro.png" alt="BuyLedger 於 iPadOS 的總覽頁" height="620"></p>
</details>

## 專案結構

```text
BuyLedger (repo)/
├── .github/                              # 版本庫層級自動化 (CI workflow)
│   ├── actions/setup-shared-build/       # 各 job 共用的步驟：安裝 JDK、還原 Gradle 與 Kotlin/Native 快取、關閉 Gradle 常駐
│   ├── scripts/                          # CI 使用的腳本：停用和測試無關的背景服務再開啟模擬器、依內容設定原始碼的修改時間
│   └── workflows/
│       ├── ci.yml                        # iOS 單元測試、共用模組測試、Android App、後端與 Kotlin 排版的檢查 (push / PR 依改動的檔案決定要跑的測試，手動觸發時全部執行)
│       └── backend-deploy.yml            # 後端部署：測試環境自動，正式環境由開發者核准
├── .editorconfig                         # Kotlin 的排版規則 (ktlint)
├── .claude/                              # AI 協作設定：rules/ (依目錄載入的規則)、skills/
├── .archify/                             # 整體、各 Feature 與 Android App 的架構圖 (HTML) 與繪製來源
├── apps/                                 # 可部署單元 (每個平台、後端服務或網站一個子目錄)
│   ├── ios/                              # Apple 平台 App (iOS / iPadOS)
│   │   ├── BuyLedger.xcodeproj/          # Xcode 專案；project.xcproj (JSON 格式) 提交、xcuserdata/ 不提交
│   │   ├── BuyLedger/                    # App source root (App / Core / Features / Shared / Resources)
│   │   ├── BuyLedgerAccessibilityIDs/    # UI 測試 identifier 常數 (App 與 UITests 共用)
│   │   ├── BuyLedgerTests/               # 單元測試 + swift-snapshot-testing baseline
│   │   ├── BuyLedgerUITests/             # UI 與啟動畫面測試
│   │   └── scripts/                      # 打包上傳 TestFlight、盤點舊資料庫、建置時編譯共用模組的腳本
│   ├── backend/                          # App 使用的後端 (Go，在 AWS Lambda 執行)
│   │   ├── cmd/                          # 兩個 Lambda 函式 (回應 App 的請求、定時更新匯率) 與部署後的實測程式
│   │   ├── infra/                        # AWS 資源的 CloudFormation 模板
│   │   ├── internal/                     # App Check 驗證、匯率、模型選單、Key 的讀取與加密
│   │   └── scripts/                      # 部署流程使用的腳本
│   ├── website/                          # buyledger.leoho.app 的靜態網頁 (隱私權政策)，由 CloudFront 提供
│   └── android/                          # Android App (開發中)：獨立的 Gradle build，以組合建置編譯 shared/
├── shared/                               # 跨平台共享內容，同時是獨立的 Gradle build (Kotlin Multiplatform)
│   ├── core-model/                       # 領域值型別與基礎介面
│   ├── domain/                           # 財務公式、統計、訂單值的變換與主檔規則
│   ├── capabilities/                     # 平台能力介面、偏好設定規則、AI 供應商目錄、憑證與模型選單的使用規則
│   ├── data/                             # 共用帳本資料庫、照片檔案與 repository
│   ├── migration/                        # 把 iOS 的 SwiftData 資料匯入共用帳本，以及清空或移開帳本
│   ├── presentation/                     # 畫面的 Store (狀態、意圖、輸出與 reducer)
│   ├── network/                          # Android 向後端取得的內容：網址、回應的解碼與解開加密的金鑰
│   ├── bridge/                           # 依賴組裝與 Swift 入口，Swift 只看得到這裡公開的內容
│   ├── debug-support/                    # 測試的種子資料、寫入內容與讀回照片的工具、讀寫失敗的替身，只給 iOS 的 Debug 建置與 Android 的裝置測試使用
│   ├── interop-probe/                    # 驗證 Kotlin 與 Swift 互通的實驗程式，只編進 Debug
│   ├── build-logic/                      # 各模組共用的建置設定與檢查
│   ├── backend-contract/                 # App 與後端的契約：路由、錯誤代碼與兩邊測試共用的 JSON 樣本
│   ├── parity-support/                   # 讀取與比對對照資料的測試程式，編進各模組的測試
│   └── fixtures/                         # 兩個平台的對照資料：parity/ 是公式與寫入結果，dataset/ 是帳本 checksum，platform/ 是平台能力，說明見 shared/README.md
├── docs/                                 # 跨平台文件：PRODUCT.md 是產品原則，DESIGN.md 是設計原則，SECURITY.md 是安全原則與威脅模型
├── openspec/                             # Spectra 規格與變更提案
└── assets/                               # README 圖片等共用素材
```

**佈局契約**：可部署單元 (平台 App、後端服務與網站) 各自放在 `apps/` 底下的一個目錄，跨平台共享內容放 `shared/`，管轄所有平台的 `openspec/`、`docs/`、`assets/`、`.github/` 留在根目錄。新平台動工時才建立目錄，repo 不放 stub。

## 平台導覽

| 平台 | 位置 | 開發指南 |
| --- | --- | --- |
| Apple (iOS / iPadOS) | `apps/ios/` | [apps/ios/README.md](apps/ios/README.md)：技術棧、環境設定、build / test、CI、發佈、架構速覽 |
| 後端 | `apps/backend/` | [apps/backend/README.md](apps/backend/README.md)：開發與測試、環境變數、log、部署與操作手冊 |
| 網站 | `apps/website/` | [apps/website/README.md](apps/website/README.md)：隱私權政策的頁面、部署到 CloudFront 的步驟 |
| Android (開發中) | `apps/android/` | [apps/android/README.md](apps/android/README.md)：環境設定、build / test、目錄結構 |

共用模組的開發指南見 [shared/README.md](shared/README.md)：JDK 與 Android SDK 需求、build / test、模組分層、Swift 介面摘要。建置 iOS App 也需要其中的 JDK。App 與後端之間的契約見 [shared/backend-contract/README.md](shared/backend-contract/README.md)。

各平台與 shared 模組的 AI 協作硬規則見該目錄的 `CLAUDE.md` (如 `apps/ios/CLAUDE.md`)，只涉特定子目錄的規則在 `.claude/rules/`；跨平台通用規範見根目錄 [`CLAUDE.md`](CLAUDE.md)。

## KMP 遷移 (3.0.0)

把 iOS App 的計算、資料庫與畫面狀態移到 Kotlin Multiplatform，iOS 維持 SwiftUI、Android 使用 Jetpack Compose。完整規則見 `openspec/` 的 `kmp-migration-governance` 規格，以下是摘要。

| 階段 | 內容 | change | 分支 | iOS 版本 |
| --- | --- | --- | --- | --- |
| 0 | 準備：對照資料、舊資料庫盤點、備份與發版規則 | `01-kmp-migration-baseline` | `kmp/phase-0-baseline` | 不出 build |
| 1 | 共用骨架與計算公式 | `02-kmp-shared-skeleton`、`03-swift-export-interop-spike`、`04-kmp-domain-parity` | `kmp/phase-1-shared-foundation` | 2.6.0 |
| 2 | 影子期：匯入並同時寫入共用資料庫 | `05-shared-ledger-database`、`06-legacy-store-import`、`07-shadow-dual-write` | `kmp/phase-2-shadow` | 2.7.0 |
| 3 | 改以共用資料庫為主 | `08-primary-store-switch` | `kmp/phase-3-primary-switch` | 2.8.0 |
| 4 | 畫面狀態移到共用程式碼 | `09-shared-store-core-and-pilot`、`10-migrate-leaf-features`、`11-migrate-lookups-campaigns`、`12-migrate-orders-and-app-coordinator` | `kmp/phase-4-shared-presentation` | 3.0.0 |
| 6 | 收尾：停止寫回 SwiftData，出 3.0.0 的 build | `13-finalize-ios-3-0-0` | `kmp/phase-6-finalize` | 3.0.0 |
| 5 | Android：共用程式碼的改動在 iOS 送審前併入並重出 build，Android App 接著合併 | `14-android-app-foundation`、`15-android-feature-screens` | `kmp/phase-5-android`、`kmp/phase-5-shared` | 3.0.0 (共用程式碼的改動) |

階段 0 至 4、階段 6 與階段 5 的 `14-android-app-foundation` 都已封存，在 `openspec/changes/archive/`；只剩 `15-android-feature-screens` 還在進行。

- **分支**：所有工作經 PR 進 `features/kmp-3.0.0`。每個階段一條分支，每個 change 完成後開一個 PR 合回；前一個 PR 還沒合併時，下一個 change 從它的分支接著開發，不停下來等。3.0.0 的 build 在手機上確認之後才合回 `main`，不等送審或上架。`main` 在這段期間只收必要的修正，合併後以 PR 併進 `features/kmp-3.0.0`。合回之後從 build 的 tag 切出 `release/ios-3.0`，Android 的後續工作從 `main` 切出、合回 `main`。
- **build**：TestFlight build 只從 `features/kmp-3.0.0` 出，上傳後在該提交標 `ios-v<版號>-b<build>`。停止寫回 SwiftData 的第一個 build 標 tag 之後，feature branch 凍結到合回 `main` 為止，只收那個 build 的修正、送審前決定的改動 (包含階段 5)，以及沒有改到 iOS App 建置輸入的改動 (Android App、文件與 change 的封存)；改到建置輸入時要重出 build，凍結從新的 tag 起算；合回之後 iOS 3.0.x 的 build 只從 `release/ios-3.0` 出，不從 `main` 出，因為 `main` 會先收進還沒在 TestFlight 確認過的改動。
- **收尾順序**：PR 同時帶實作與版號 → 合併 → 打包、上傳並標 tag → 在有正式資料的手機上確認 → 封存 (archive) change，不等 feature branch 合回 `main`；封存之後的調整另開 change 或 PR。Android 的 build 在沒有手機時以模擬器確認即可封存，不必先上傳到 Google Play；公開發佈前仍要在手機上確認。`09` 至 `12` 共用 `12` 的 build：依序合併後只出一個 build，一次確認，再依序封存。
- **進場條件**：每個階段的第一個 change 先核對規格列出的條件 (例如影子期走完一輪完整代購，而且比對沒有不符)，不成立就不合併、不出 build。`08` 之後的 change 可以在條件成立之前先在自己的分支開發。
- **回退**：TestFlight build 上傳 90 天後過期，仍要用來回退的 build 在到期前續期。目前可以換回的版本列在 [`apps/ios/README.md`](apps/ios/README.md) 的「回退用的 build」。改以共用資料庫為主之後，切換前的版本只能裝回 2.7.0：更早的版本不知道資料庫已經切換，用它們新增的資料之後會被刪除。2.7.0 已經過期，要先從 tag 重新上傳。
- **裝置備份**：安裝會改變資料流程的 build 之前先備份，步驟見 [apps/ios/README.md](apps/ios/README.md#kmp-遷移期間的裝置備份)。

## 產品政策

- **UI 寧可顯示空狀態也不顯示假資料**：API 失敗或無資料時顯示空狀態，不繪空圖表也不退回 hardcoded 數字。
- **幣別清單動態載入、不可 hardcode**：快取 7 天。

## Spec-Driven Development

本專案採用 [Spectra](https://github.com/kaochenlong/spectra-app) (SDD)：規格在 `openspec/specs/`，變更提案在 `openspec/changes/`，工作流程為 `discuss?` → `propose` → `apply` ⇄ `ingest` → `verify` / `review` → `archive`。各步驟的 skill 與貢獻者注意事項見 [`CLAUDE.md`](CLAUDE.md)。
