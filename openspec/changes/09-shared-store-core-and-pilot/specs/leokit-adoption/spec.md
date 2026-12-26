## Purpose

定義 BuyLedger 改用 LeoKit 設計系統的方式：iOS 取得 LeoKit 的途徑、每個 feature 的兩步驟改寫、視覺數值的來源，以及 LeoKit 沒有對應元件時的處理。不涵蓋共用 Store 的規則 (見 `shared-presentation-store`)，也不涵蓋既有設計系統的入口掃描 (見 `design-system-hygiene`)。

## ADDED Requirements

### Requirement: iOS consumes LeoKit as a pinned remote package

The iOS app SHALL depend on LeoKit through Swift Package Manager from `https://github.com/leoho0722/LeoKit.git` with an exact version requirement, and resolving it SHALL NOT require any credential. Changing the pinned LeoKit version afterwards SHALL be done in a pull request of its own.

#### Scenario: Resolving packages in continuous integration

- **WHEN** continuous integration resolves the iOS packages in a clean environment
- **THEN** LeoKit resolves at the pinned exact version without any repository secret

### Requirement: Each feature moves to the shared store before it adopts LeoKit

For each feature migrated in Phase 4, the change of its state management to a shared store and the change of its screen to LeoKit components SHALL be separate commits. The first commit SHALL pass the existing snapshot tests without updating any reference image; the second commit SHALL update the reference images of that feature only, including one image each for the largest Dynamic Type size and for the dark appearance.

#### Scenario: The store commit of a feature

- **WHEN** the snapshot tests run on the commit that only changes the state management of the customers screen
- **THEN** every snapshot test passes and no reference image has been modified

#### Scenario: The LeoKit commit of a feature

- **WHEN** the reference images of the commit that moves the customers screen to LeoKit are compared with the commit before it
- **THEN** only images of the customers screen differ

### Requirement: Components without a LeoKit counterpart use LeoKit tokens

A component that LeoKit does not provide, such as a chart or the heat map, SHALL stay in the app design system and SHALL take its colors, spacing, radius and typography from LeoKit tokens once its feature adopts LeoKit. Colors that only tell categories apart, such as the segments of a cost breakdown, SHALL stay in the palette of the app design system as long as LeoKit has no categorical colors, because its status colors carry a meaning. Text and number input fields SHALL stay in the app design system in the same way as long as the LeoKit fields do not offer focus, text selection and the keyboard type. A component or a color of the app design system that no screen uses after an adoption SHALL be removed.

#### Scenario: A color used only by an adopted feature

- **GIVEN** a rank badge color that only the customers screen uses
- **WHEN** the customers screen adopts LeoKit
- **THEN** the color is removed from the app design system

#### Scenario: A component that other screens still use

- **GIVEN** an avatar component that the customers screen and the order list use
- **WHEN** the customers screen adopts LeoKit
- **THEN** the component stays, and the order list looks the same as before

### Requirement: Screens take visual values only from tokens

SwiftUI code of the features SHALL take colors, font sizes, spacing, padding and corner radii only from LeoKit tokens or the app design system. A source scan SHALL fail when a feature uses a literal color constructor, a literal system font size or a numeric literal for padding, edge insets, spacing or corner radius, including a literal in one branch of a conditional value. A size scaled by a ratio of a component's own dimension SHALL be accepted. Exceptions SHALL be listed in the scan by file with a stated reason. During Phase 4, a file of a feature that has not adopted LeoKit SHALL be accepted only when it is listed as an exception that names the change adopting it, and the commit in which a feature adopts LeoKit SHALL remove its files from the exceptions. A file that uses LeoKit SHALL NOT be listed as an exception.

#### Scenario: A literal padding

- **WHEN** a screen that is not listed as an exception contains `.padding(13)`
- **THEN** the visual token scan fails and names the file and the line

#### Scenario: A token value

- **WHEN** a screen uses a LeoKit spacing token for its padding
- **THEN** the visual token scan passes

#### Scenario: The customers screen adopts LeoKit

- **WHEN** the commit that moves the customers screen to LeoKit is checked
- **THEN** no file of the customers screen is listed as an exception of the visual token scan
