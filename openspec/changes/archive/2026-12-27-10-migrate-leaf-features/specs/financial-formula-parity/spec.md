## Purpose

確保遷移期間同一個財務公式的 Swift 實作與 Kotlin 實作，對同一份輸入算出逐位相同的結果：以 Swift 現行實作錄製的 JSON fixture 為共同基準，兩端各自以它驗證。不涵蓋公式本身的業務定義 (見 `order-financial-formula`、`quote-pricing-formula`)，也不涵蓋資料庫內金額的存放 (見 `shared-ledger-database`)。

## ADDED Requirements

### Requirement: A fixture outlives the Swift implementation of its subject

When the Swift implementation of a fixture subject is removed because the app uses the Kotlin implementation instead, its Swift parity test SHALL be removed in the same change and its fixture file SHALL remain as the reference for the Kotlin implementation. After that, the expected values of the fixture SHALL change only together with a recorded decision about the formula, and the Kotlin implementation and the fixture SHALL change in the same pull request.

#### Scenario: Removing the Swift dashboard statistics

- **WHEN** the Swift dashboard statistics are deleted
- **THEN** the Swift parity test for `dashboard-stats` is deleted in the same change, `dashboard-stats.json` stays, and the Kotlin parity tests still pass
