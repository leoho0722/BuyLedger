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
