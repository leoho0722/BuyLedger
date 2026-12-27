## Purpose

定義 BuyLedger 改用 LeoKit 設計系統的方式：各平台取得 LeoKit 的途徑、視覺數值的來源，以及 LeoKit 沒有對應元件時的處理。不涵蓋共用 Store 的規則 (見 `shared-presentation-store`)，也不涵蓋既有設計系統的入口掃描 (見 `design-system-hygiene`)。

## ADDED Requirements

### Requirement: Android screens take visual values only from LeoKit tokens

Kotlin sources of the Android screens SHALL take colors, spacing, sizes, corner radii and type styles only from the LeoKit theme. A literal value that is converted to `dp`, `sp` or `em`, a constructed or named color, and a color or a dimension that is read from a resource SHALL appear only where an allow list permits it, and every entry of the list SHALL state a reason. Only two entries SHALL cover a whole file: the palette file, which holds the category colors, the gradient of the overview and the depth levels of the heatmap that LeoKit does not have, and the file with the default sizes of the charts. The values of the palette SHALL equal the ones of the iOS app in light and dark appearance. Material 3 components SHALL be used only inside the Android app design system or through an allow list entry; a component that LeoKit lacks, such as a chart, SHALL live in the app design system and SHALL use LeoKit tokens and these two files. Files of the app design system SHALL be scanned for sizes and colors like any other file. A JVM scan test SHALL fail on any other occurrence, and SHALL fail when an entry of the allow list is no longer used.

#### Scenario: A hard-coded padding

- **WHEN** a screen adds `Modifier.padding(13.dp)`
- **THEN** the scan test fails and names the file and line

#### Scenario: A Material component on a screen

- **WHEN** a screen outside the app design system uses the Material 3 `Button` directly
- **THEN** the scan test fails and names the file and line

#### Scenario: An allowed exception

- **GIVEN** an allow list entry with its reason
- **WHEN** the scan test runs
- **THEN** that occurrence does not fail the test

#### Scenario: A color outside the palette file

- **WHEN** a component of the app design system other than the palette writes `Color(0xFF0088FF)`
- **THEN** the scan test fails and names the file and line

#### Scenario: An exception that nothing uses

- **GIVEN** an allow list entry for a component that no source file uses any more
- **WHEN** the scan test runs
- **THEN** it fails and names the entry

#### Scenario: Text on the palette colors

- **WHEN** the JVM test calculates the contrast between each depth level of the heatmap and its text, and between both ends of the overview gradient and its text, in light and dark appearance
- **THEN** every ratio is at least 4.5 to 1
