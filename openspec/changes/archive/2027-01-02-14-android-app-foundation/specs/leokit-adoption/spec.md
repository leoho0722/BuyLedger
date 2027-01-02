## Purpose

定義 BuyLedger 改用 LeoKit 設計系統的方式：各平台取得 LeoKit 的途徑、視覺數值的來源，以及 LeoKit 沒有對應元件時的處理。不涵蓋共用 Store 的規則 (見 `shared-presentation-store`)，也不涵蓋既有設計系統的入口掃描 (見 `design-system-hygiene`)。

## ADDED Requirements

### Requirement: Android consumes LeoKit as a pinned artifact without credentials

The Android app SHALL depend on the LeoKit Compose library at one exact version, and resolving it SHALL NOT require any credential on a developer machine or in continuous integration. Changing the LeoKit version SHALL be done in a pull request of its own. The Android app SHALL apply the LeoKit theme so that light and dark appearance follow the system setting, and the pinned LeoKit version SHALL map its color and type tokens to the Material 3 color scheme and typography, so that a Material component used inside the theme takes the LeoKit tokens.

#### Scenario: Building from a clean environment

- **GIVEN** a machine without any package registry credential
- **WHEN** the Android debug build runs
- **THEN** LeoKit resolves at the pinned version and the build succeeds

#### Scenario: Switching the system to dark appearance

- **WHEN** the system appearance changes to dark while the customer list is shown
- **THEN** the screen uses the LeoKit dark tokens

#### Scenario: A Material component inside the LeoKit theme

- **GIVEN** the system appearance is dark
- **WHEN** a Material 3 component without a LeoKit counterpart is shown in a test screen
- **THEN** its colors come from the LeoKit dark tokens
