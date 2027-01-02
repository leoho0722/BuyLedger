## Purpose

規範 3.0.0 Kotlin Multiplatform 遷移期間的工作流程：分支與 PR 的走法、TestFlight build 的來源與版本、安裝會改變資料流程的 build 前的裝置備份、舊 store 的唯讀盤點，各階段的進場條件，以及開 PR 前的獨立審查與代選決定的紀錄。不涵蓋 SwiftData 遷移鏈本身的規則 (見 `schema-migration-plan`)，也不涵蓋 CI 的檢查內容 (見 `ci-guardrails`)。

## ADDED Requirements

### Requirement: Android test builds come only from the integration branch

Every Android build uploaded to a Google Play testing track SHALL be built from a commit on `main` that already contains the merged pull request of the change it ships. It SHALL NOT be built from a phase branch or from the frozen feature branch. The version change of an uploaded build SHALL be made inside the pull request of the change it ships. Each uploaded build SHALL be tagged on that commit as `android-v<versionName>-b<versionCode>`, and its version code SHALL be greater than every version code uploaded before. The signing key SHALL NOT be stored in the repository.

#### Scenario: Uploading the first Android build

- **WHEN** the Android foundation change has merged into `main` and the first build is uploaded to the internal testing track
- **THEN** the build comes from `main` with version name 3.0.0, and its commit carries a tag such as `android-v3.0.0-b1`

#### Scenario: Looking for signing material in the repository

- **WHEN** the repository is searched for keystore files and signing passwords
- **THEN** none are found
