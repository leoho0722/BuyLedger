## RENAMED Requirements

- FROM: `### Requirement: Date section titles and timestamps follow the injected calendar's time zone`
- TO: `### Requirement: Date section titles follow the time zone that grouped them and the order timestamp follows the environment's time zone`

## MODIFIED Requirements

### Requirement: Localized text references use resources and a single resolution entry

Production code SHALL carry String Catalog keys as `LocalizedStringResource` values, not as `String`, including in the state of a screen, shared values, enumeration payloads, enumeration properties, function return values, and component parameters; a `LocalizedStringKey` SHALL be built only from a string literal, never from a `String` value. A localized text with arguments SHALL be built from an explicit structured key and a default value whose interpolations supply the arguments in the order of the catalog's positional specifiers. Conversion of a `LocalizedStringResource` to `String` SHALL go through `AppLanguage`'s single resolution entry, which applies the selected App language; no other production code SHALL call `String(localized:)` or look up localized strings in a bundle. A shared component that displays both catalog keys and user data SHALL accept them through separate inputs, and user data SHALL be displayed verbatim even when it equals a catalog key.

#### Scenario: Resolution follows the App language rather than the system language

- **GIVEN** the system language is Traditional Chinese and the selected App language is English
- **WHEN** `AppLanguage.english` resolves the resource for `common.action.cancel`
- **THEN** the result is `Cancel`

#### Scenario: Arguments keep plural and positional behavior

- **WHEN** the selected-count resource for `orders.batch.message.selectedCount` is resolved with counts 1 and 2
- **THEN** the results match the catalog's plural variations for each language

##### Example: Selected count text

| App language | Count | Displayed text |
| --- | --- | --- |
| Traditional Chinese | 2 | `已選 2 筆` |
| English | 1 | `1 Selected` |
| English | 2 | `2 Selected` |

#### Scenario: Legacy string-key APIs are absent

- **WHEN** the production source is scanned
- **THEN** `AppLanguage.format`, `localizedString(forKey:`, `extractKeyAndArgs`, and `String.LocalizationValue` do not appear
- **THEN** `String(localized:` appears only in `AppLanguage.swift`
- **THEN** every `LocalizedStringKey(` is followed by a string literal

#### Scenario: User data equal to a key stays verbatim in a shared component

- **GIVEN** an order whose item category is named `orders.list.label.merged`
- **WHEN** the order row shows the category tag in English
- **THEN** the tag shows `orders.list.label.merged`, not the translated status `Merged`

#### Scenario: Open screens update when the App language changes

- **GIVEN** the campaign list shows a load failure message in Traditional Chinese
- **WHEN** the user switches the App language to English without relaunching
- **THEN** the message and the root navigation title are shown in English

### Requirement: Date section titles follow the time zone that grouped them and the order timestamp follows the environment's time zone

Date section titles that group orders or campaigns by day, month or year SHALL be formatted with the time zone that was used to group them, so a date is never grouped under one day and titled with another. The day sections of the merge candidates are the exception: they SHALL be titled with the time zone of the SwiftUI environment, which is also the time zone that groups them unless the device time zone changes while the candidates are shown. Orders and campaigns SHALL use the same wording and date fields for today, yesterday, another day of the current year and a day of another year. The full timestamp shown in the order editor SHALL be formatted with the time zone of the SwiftUI environment, which follows the device unless the app root fixes it, and SHALL always print a Gregorian year, month and day, so a device set to another calendar system does not change the printed year.

#### Scenario: An order near midnight is titled with the day it is grouped under

- **GIVEN** the injected calendar uses Asia/Taipei, the device time zone is America/Los_Angeles, and an order was created at 2026-04-26 00:30 Taipei time
- **WHEN** the orders list groups the order by day
- **THEN** the order appears under the section titled for 2026-04-26

#### Scenario: Campaign month titles use the injected time zone

- **GIVEN** the injected calendar uses Asia/Taipei and a campaign started at 2026-05-01 00:30 Taipei time
- **WHEN** the campaigns list groups campaigns by month
- **THEN** the campaign appears under the section titled for May 2026

#### Scenario: The order editor shows the timestamp in the environment's time zone

- **GIVEN** the environment's time zone is Asia/Taipei and an order is dated 2026-04-26 14:30 Taipei time
- **WHEN** the user opens the order editor
- **THEN** the timestamp shown for the order is 2026/04/26 14:30:00

#### Scenario: The editor timestamp keeps the Gregorian year under another calendar system

- **GIVEN** the device uses the Republic of China calendar, the environment's time zone is Asia/Taipei, and an order is dated 2026-04-26 14:30 Taipei time
- **WHEN** the user opens the order editor
- **THEN** the timestamp shown for the order is 2026/04/26 14:30:00



---

### Requirement: Language preference persistence

The App SHALL persist the selected App language with the other stored settings under the key `settings.language` and SHALL restore it during App startup before the user visits Settings.

#### Scenario: Relaunch restores English

- **GIVEN** the user selected English and terminated the App
- **WHEN** the App is launched again
- **THEN** the root interface restores English without requiring navigation to Settings

#### Scenario: Invalid persisted preference falls back safely

- **GIVEN** the stored settings contain an unsupported language raw value
- **WHEN** settings are loaded
- **THEN** the language state becomes Traditional Chinese and all other stored settings retain their stored values




---

### Requirement: Language selection in Settings

The Settings screen SHALL provide an App language Picker with Traditional Chinese and English options.

#### Scenario: User selects English

- **GIVEN** the App is displaying Traditional Chinese
- **WHEN** the user opens More, navigates to Settings, and selects English
- **THEN** the current interface updates to English without restarting or resetting the navigation stack

#### Scenario: User selects Traditional Chinese

- **GIVEN** the App is displaying English
- **WHEN** the user selects Traditional Chinese in the App language Picker
- **THEN** the current interface updates to Traditional Chinese without restarting or resetting the navigation stack




---

### Requirement: Root navigation titles follow the selected App language

The App SHALL present the Dashboard, Orders, Campaigns, Insights, and More root navigation titles using the selected App language. The title presentation path SHALL resolve the String Catalog through the single resolution entry with the locale of the selected App language, so it remains correct after an in-app language change.

#### Scenario: Root titles update in both directions

- **GIVEN** the user is on each root tab in turn
- **WHEN** the user selects English
- **THEN** the navigation titles are `Overview`, `Orders`, `Campaigns`, `Insights`, and `More`
- **WHEN** the user selects Traditional Chinese
- **THEN** the navigation titles are `總覽`, `訂單`, `開團`, `分析`, and `更多`




---
