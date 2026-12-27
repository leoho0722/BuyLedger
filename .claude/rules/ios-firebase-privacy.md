---
paths:
  - "apps/ios/BuyLedger/App/AppLaunchConfigurator.swift"
  - "apps/ios/BuyLedger/App/LaunchMode.swift"
  - "apps/ios/BuyLedger/Core/Firebase/**"
  - "apps/ios/BuyLedger/Core/Telemetry/TelemetryService*.swift"
  - "apps/ios/BuyLedger/Resources/**"
  - "apps/ios/BuyLedger.xcodeproj/project.xcproj"
  - "apps/ios/BuyLedgerTests/Guards/AppCheckConfigurationTests.swift"
  - "apps/ios/BuyLedgerTests/Guards/PrivacyManifestTests.swift"
  - ".github/workflows/**"
---

# iOS Firebase、隱私清單與簽署設定

- **Firebase 只用於遙測 (崩潰與使用分析) 與 App Check**，帳本純本機 (只存在裝置上的共用資料庫與 SwiftData，CloudKit `.disabled`)；連結的產品以 `project.xcproj` 為準。
    - `GoogleService-Info.plist` 放在 `BuyLedger/Resources/` (gitignored)。
    - 已連結的產品即使只用 SDK 預設收集也刻意保留，是否縮減由使用者重新評估。
- **改動 Firebase 產品組合時同步更新 `PrivacyInfo.xcprivacy`**：`NSPrivacyCollectedDataTypes` 與 `NSPrivacyTrackingDomains` 要與實際連結的產品逐項相符，不多不漏 (`PrivacyManifestTests` 守門)。
- **`NSPrivacyAccessedAPITypes` 要涵蓋 Swift 與共用 Kotlin 模組實際呼叫的 API**：共用模組編進同一個執行檔，沒有自己的隱私清單；兩邊任一處新增或移除需申報原因的 API (檔案時間戳、磁碟空間、`UserDefaults` 等) 時，同步更新清單與 `PrivacyManifestTests` 的預期。
- **`PrivacyInfo.xcprivacy` 不可加進 `project.xcproj` 中 `BuyLedger` 資料夾 `membership-exceptions` 的 `exclusions`**：它靠不在排除清單內才被收進 bundle；同目錄的 `Info.plist`、`BuyLedger.entitlements`、`Config*.xcconfig` 與範本檔都在清單內，「為了一致」加進去不會報錯，直到送審才被 Apple 擋下。
- **遙測強制開啟，設定頁不提供任何遙測 UI**：產物不對外散布，揭露只放在 `PrivacyInfo.xcprivacy`。
    - `GoogleService-Info.plist` 的 `IS_ANALYTICS_ENABLED` 在 iOS 無效，重新下載設定檔帶回時要移除，避免暗示它能關閉 Analytics。
- **`TelemetryService.enableCollection()` 每次啟動初始化後都呼叫**：Analytics／Crashlytics 的執行期開關會持久化，要覆寫裝置上殘留的停用狀態。
- **Performance 的初始狀態與 App Check 的提供者都必須在 `FirebaseApp.configure()` 之前設定**：`AppLaunchConfigurator.configure(mode:firebaseSetupClient:telemetryService:crashDiagnosticsClient:persistenceStatus:signal:)` 依序為 `LaunchMode` 判斷 (單元測試與 UI 測試直接略過)、`enablePreInitializationCollection()`、`installAppCheckProvider()`、`configureApp()`、`enableCollection()`；之後才設定提供者不會生效，也沒有錯誤。
    - 值是常數也不能把第一步移到初始化之後。
    - `Performance.sharedInstance()` 只在 `TelemetryService` 內呼叫，`AppLaunchConfigurator` 不直接呼叫 Performance API。
- **App Check 的提供者由建置設定決定**：Release 用 App Attest，Debug 用除錯用的提供者 (模擬器不支援 App Attest)；除錯用的提供者只能出現在 `#if DEBUG` 之內，否則 Release 的每個後端請求都會被拒絕 (`AppCheckConfigurationTests` 守門)。
    - token 的自動更新只由 `Info.plist` 的 `FirebaseAppCheckTokenAutoRefreshEnabled` 關閉，程式碼不可設定 `isTokenAutoRefreshEnabled`：SDK 會把程式碼設定的值存進偏好並優先使用。
- **`OTHER_LDFLAGS = "-ObjC"` (Firebase 所需) 與「Run Script: Crashlytics Symbol Upload」build phase 不可移除**：移除 Crashlytics 產品時要一併刪掉該 build phase，否則腳本路徑消失、build 失敗。
- **`GoogleService-Info.example.plist` 只給 CI 用**：CI 建置前複製成正式檔名，因為缺少設定檔時「Run Script: Crashlytics Symbol Upload」build phase 的同步驗證會讓 build 失敗 (`Could not get GOOGLE_APP_ID in Google Services file from build environment`)。
    - 乾淨 clone 缺少設定檔時，一般啟動也會在 `FirebaseApp.configure()` 崩潰 (單元測試與 UI 測試模式略過 Firebase 初始化，不受影響)。
    - 本機開發用真實的 `GoogleService-Info.plist`，不拿範本覆蓋。
    - 範本值一律是明顯的假字串，且列在 membership 排除清單內、不進 bundle。
- **App 的 entitlements 只寫在 `BuyLedger/Resources/BuyLedger.entitlements`** (`CODE_SIGN_ENTITLEMENTS`)：App Groups、CloudKit 與 Push 的設定也加在這裡，否則 runtime 讀不到。
    - App Attest 的環境固定是 `production`，Debug 也一樣：App Check 不接受開發環境的證明。
    - 新的 key (CloudKit container、`aps-environment` 等) 等 Apple Developer 帳號開啟對應的 capability 之後才加 (未 provision 會讓 codesign 失敗)。
    - CloudKit container、iCloud capability 與 entitlements 的變更要在 PR 中明確說明。
