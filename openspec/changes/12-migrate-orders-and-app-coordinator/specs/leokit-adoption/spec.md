## Purpose

定義 BuyLedger 改用 LeoKit 設計系統的方式：iOS 取得 LeoKit 的途徑、視覺數值的來源，以及 LeoKit 沒有對應元件時的處理。不涵蓋共用 Store 的規則 (見 `shared-presentation-store`)，也不涵蓋既有設計系統的入口掃描 (見 `design-system-hygiene`)。

## RENAMED Requirements

- FROM: `### Requirement: Components without a LeoKit counterpart use LeoKit tokens`
- TO: `### Requirement: Components without a LeoKit counterpart stay in the app design system`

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

### Requirement: Components without a LeoKit counterpart stay in the app design system

A component that LeoKit does not provide, such as a chart or the photo viewer, SHALL stay in the app design system and SHALL take its colors, spacing, radius and typography from LeoKit tokens or from the palette and the tokens of the app design system, except for the white, black and clear that `color-system-foundation` allows. A dimension that only the drawing of one component uses, such as the corner radius of a chart bar, MAY be a constant of that component. The color scale of the heat map SHALL stay in the app design system as well. Colors that only tell categories apart, such as the segments of a cost breakdown, SHALL stay in the palette of the app design system as long as LeoKit has no categorical colors, because its status colors carry a meaning. Text and number input fields SHALL stay in the app design system in the same way as long as the LeoKit fields do not offer focus, text selection and the keyboard type. A component or a color of the app design system that no screen uses after an adoption SHALL be removed.

#### Scenario: A color used only by an adopted feature

- **GIVEN** a rank badge color that only the customers screen uses
- **WHEN** the customers screen adopts LeoKit
- **THEN** the color is removed from the app design system

#### Scenario: A component that other screens still use

- **GIVEN** an avatar component that the customers screen and the order list use
- **WHEN** the customers screen adopts LeoKit
- **THEN** the component stays, and the order list looks the same as before

## REMOVED Requirements

### Requirement: Each feature moves to the shared store before it adopts LeoKit

**Reason**: The requirement governed how the commits of each feature migrated in Phase 4 were split. Every one of those features has moved to a shared store and to LeoKit, so nothing is left for it to govern.
**Migration**: No requirement replaces it. It only governed how the commits of the features migrated in Phase 4 were split, and every one of those features has moved to a shared store and to LeoKit. The visual values of the screens stay governed by the `leokit-adoption` requirement "Screens take visual values only from tokens".
