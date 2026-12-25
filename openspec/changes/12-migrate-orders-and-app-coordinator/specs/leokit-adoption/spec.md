## Purpose

定義 BuyLedger 改用 LeoKit 設計系統的方式：iOS 取得 LeoKit 的途徑、每個 feature 的兩步驟改寫、視覺數值的來源，以及 LeoKit 沒有對應元件時的處理。不涵蓋共用 Store 的規則 (見 `shared-presentation-store`)，也不涵蓋既有設計系統的入口掃描 (見 `design-system-hygiene`)。

## MODIFIED Requirements

### Requirement: Screens take visual values only from tokens

SwiftUI code of the features SHALL take colors, font sizes, spacing, padding and corner radii only from LeoKit tokens or the app design system. A source scan SHALL fail when a feature uses a literal color constructor, a literal system font size or a numeric literal for padding, edge insets, spacing or corner radius, including zero and a literal in one branch of a conditional value. A size scaled by a ratio of a component's own dimension SHALL be accepted. The scan SHALL cover every source file of the features without a list of exceptions, and SHALL fail when it finds no source file.

#### Scenario: A literal padding

- **WHEN** a screen contains `.padding(13)`
- **THEN** the visual token scan fails and names the file and the line

#### Scenario: A token value

- **WHEN** a screen uses a LeoKit spacing token for its padding
- **THEN** the visual token scan passes

#### Scenario: A literal in one branch of a conditional value

- **WHEN** a screen contains `.padding(.top, isFirst ? 0 : LKSpacing.spacing8)`
- **THEN** the visual token scan fails and names the file and the line

#### Scenario: No source file to scan

- **WHEN** the folder given to the scan contains no Swift file
- **THEN** the visual token scan fails instead of reporting no violation
