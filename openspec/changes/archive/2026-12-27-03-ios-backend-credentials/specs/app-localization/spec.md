## MODIFIED Requirements

### Requirement: String Catalog extraction state matches source references

The Localizable String Catalog SHALL keep each entry's extraction state consistent with how hand-written source code references its key, so that Xcode reports no stale entries and building the App in Xcode does not rewrite the catalog. Whether a key is extracted SHALL be judged from the compiler's extracted strings of hand-written source files only, excluding the Swift symbols Xcode generates for manually managed entries. Code inside `#Preview` SHALL NOT count as a reference, because Xcode marks a key referenced only there as stale; preview code SHALL use keys that App code references, or verbatim text. A component parameter that receives a catalog key SHALL be typed `LocalizedStringResource` (or another type whose string literals the compiler extracts), so literal call sites are extracted. An entry SHALL be marked as manually managed only when its key is not extracted from hand-written source code in at least one of the Debug and Release configurations, such as a literal compiled only under `DEBUG`, and each remaining manually managed entry SHALL have its reason recorded. A key with no reference in hand-written source code SHALL be removed from the catalog. Source code SHALL NOT pass verbatim text, such as preview sample copy, empty field titles, or user-entered names, through APIs whose string literals or interpolations the compiler extracts as catalog keys.

#### Scenario: Catalog has no stale entries

- **WHEN** the Localizable String Catalog is validated
- **THEN** no entry has the extraction state `stale`

#### Scenario: Building in Xcode leaves the catalog unchanged

- **GIVEN** the SHA-256 of `Localizable.xcstrings` is recorded before the build
- **WHEN** the `BuyLedger` scheme is built in the Xcode IDE
- **THEN** the SHA-256 of `Localizable.xcstrings` is unchanged after the build
- **THEN** Xcode reports zero warnings for `Localizable.xcstrings`

#### Scenario: Extracted keys and catalog entries match in both configurations

- **GIVEN** the compiler's extracted strings of the Debug and Release builds, excluding generated symbol sources
- **WHEN** they are compared with the catalog
- **THEN** every extracted key exists in the catalog
- **THEN** every catalog key without an extraction state is extracted in both configurations
- **THEN** no manually managed entry is extracted in both configurations

#### Scenario: Component parameter literal is extracted

- **GIVEN** `DashboardKPITile` receives the literal `dashboard.overview.label.revenue` through a `LocalizedStringResource` parameter
- **WHEN** the catalog entry for `dashboard.overview.label.revenue` is inspected after building
- **THEN** the entry has no extraction state
- **THEN** its `zh-Hant` and `en` values remain `營業額` and `Revenue`

#### Scenario: Resource returned from a function is extracted

- **GIVEN** the order write failure mapping returns `orders.general.message.orderSavedTry` as a `LocalizedStringResource` literal
- **WHEN** its String Catalog entry is inspected after building
- **THEN** the entry has no extraction state
- **THEN** its `zh-Hant` and `en` values remain `訂單儲存失敗，請稍後再試。` and `The order could not be saved. Try again later.`

#### Scenario: A key that Release starts to use loses the manual mark

- **GIVEN** `orders.general.label.model` was referenced only inside `#if DEBUG`, and the settings page now shows it in every build
- **WHEN** the extracted strings of the Debug and Release builds are compared with the catalog
- **THEN** the key is extracted in both configurations and its catalog entry has no extraction state
- **THEN** its `zh-Hant` and `en` values remain `模型` and `Model`

#### Scenario: Unreferenced key is removed

- **GIVEN** no hand-written source file references `common.general.label.workspace`
- **WHEN** the Localizable String Catalog is validated
- **THEN** the catalog contains no entry for `common.general.label.workspace`

#### Scenario: Campaign name equal to a key is shown verbatim

- **GIVEN** an order is assigned to a campaign named `orders.detail.label.unassigned`
- **WHEN** the order editor shows the campaign row in English
- **THEN** the row shows `orders.detail.label.unassigned` verbatim instead of its translation
