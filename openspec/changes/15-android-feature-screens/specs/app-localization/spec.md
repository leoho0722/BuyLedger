## MODIFIED Requirements

### Requirement: Supported App languages

The App SHALL organize all shipped user-facing iOS and iPadOS interface text in String Catalogs (`Localizable.xcstrings` and `InfoPlist.xcstrings`) using lowercase structured English keys conforming to the format `<domain>.<component>.<elementType>.<descriptor>`. Identifiers containing multiple words SHALL use `lowerCamelCase`. The App SHALL maintain complete translations for Traditional Chinese (`zh-Hant`) and English (`en`), and on iOS SHALL use Traditional Chinese as the fallback when no valid language preference is stored. On Android the texts SHALL be string resources with the same two languages, and the language without a stored choice SHALL be the one that `android-app` defines for the system per-app language.

#### Scenario: First launch uses Traditional Chinese

- **GIVEN** `settings.language` is absent or contains an unknown value
- **WHEN** the iOS App launches
- **THEN** all shipped interface text is presented in Traditional Chinese

#### Scenario: Both supported localizations are complete

- **WHEN** the Localizable String Catalog is validated
- **THEN** every shipped key has a non-empty Traditional Chinese value and a non-empty English translation
- **THEN** translations are not empty placeholders or raw key literals

##### Example: Dashboard title has both values

- **GIVEN** the shipped static key is `common.action.cancel`
- **WHEN** its `zh-Hant` and `en` String Catalog entries are inspected
- **THEN** the values are `取消` and `Cancel`, respectively

#### Scenario: English mode has no shipped static Chinese residue

- **GIVEN** the user selected English
- **WHEN** the user navigates through reachable screens and layouts
- **THEN** every shipped navigation title, section header, control, status, filter, empty state, and relative date header is presented in English
- **THEN** user-entered content, external data, brand names, and identifiers remain unchanged

### Requirement: Language preference persistence

The App SHALL persist the selected App language and SHALL restore it during App startup before the user visits Settings. On iOS the language SHALL be persisted with the other stored settings under the key `settings.language`. On Android the system per-app language setting SHALL be the only place that stores it, because the user can also change it in the system settings.

#### Scenario: Relaunch restores English

- **GIVEN** the user selected English and terminated the App
- **WHEN** the App is launched again
- **THEN** the root interface restores English without requiring navigation to Settings

#### Scenario: Invalid persisted preference falls back safely

- **GIVEN** the stored settings of the iOS App contain an unsupported language raw value
- **WHEN** settings are loaded
- **THEN** the language state becomes Traditional Chinese and all other stored settings retain their stored values
