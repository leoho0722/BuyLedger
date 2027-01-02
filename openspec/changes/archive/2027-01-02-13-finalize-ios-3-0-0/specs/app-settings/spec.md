## MODIFIED Requirements

### Requirement: Stored preference keys survive code renames

The key under which each preference is stored SHALL remain unchanged when the code identifiers that hold the preference are renamed. A value written by an earlier version SHALL be read by a later version without migration, except that the AI summary model is read only together with the AI summary provider it was saved with, as specified in ai-order-summary; a model stored without a provider reads as the default provider's default model.

#### Scenario: Values written under the existing keys are read after a rename

- **WHEN** every preference is written under the keys used before the identifier renames and the settings are read by the renamed code
- **THEN** every preference reads back the written value

##### Example: the stored keys that stay fixed

| Preference | Stored key |
| ---------- | ---------- |
| interface language | `settings.language` |
| default order currency | `settings.defaultCurrency` |
| monthly net profit goal | `settings.monthlyProfitGoalTwd` |
| AI summary toggle | `settings.useAiSummary` |
| AI summary provider | `settings.aiSummaryProvider` |
| AI summary model | `settings.aiSummaryModel` |
| app lock toggle | `settings.isBiometricUnlockEnabled` |
| choice about usage, crash and performance records | `settings.telemetryConsent` |

#### Scenario: A model stored without a provider is not read back

- **WHEN** a model name is stored under `settings.aiSummaryModel` and nothing is stored under `settings.aiSummaryProvider`, and the settings are read
- **THEN** the AI summary model reads as the default provider's default model instead of the stored name

### Requirement: Settings are available from the first frame

The persisted preferences SHALL be read at launch and held for the whole process, so that the first rendered frame already reflects them, including the interface language and the overview's monthly goal. A screen SHALL receive the held preferences when it is created rather than load them afterwards. The settings screen SHALL be the only writer of the persisted preferences, except that the page asking for consent writes the first choice about usage, crash and performance records, as specified in telemetry-transparency. After each write the held preferences and every value that another screen or window derives from them SHALL be updated; refreshing another screen SHALL NOT re-read them from storage.

#### Scenario: The first frame uses the persisted language

- **WHEN** the app launches with English stored as the interface language
- **THEN** the first frame is rendered in English, without first rendering the default language

##### Example: state at construction

- **GIVEN** stored settings of English, USD, and a monthly goal of 120,000
- **WHEN** the app creates its preferences at launch, before any screen exists
- **THEN** the held preferences are English, USD, and 120,000, and the first state of a settings screen opened afterwards shows the same values

#### Scenario: The overview goal uses the stored goal from the first frame

- **WHEN** the app launches with a stored monthly net profit goal that differs from the documented default
- **THEN** the overview's goal progress uses the stored goal from the first frame, without waiting for the settings screen to be opened

##### Example: stored goal of 50,000

- **GIVEN** the stored monthly net profit goal is 50,000
- **WHEN** the overview is created at launch, before it has read any order
- **THEN** its monthly goal is 50,000, not the default 80,000

#### Scenario: A settings write reaches every screen

- **WHEN** the user changes a preference on the settings screen
- **THEN** the value is written to storage once, and the held preferences and the values that the other screens and windows derive from them change to the new value

##### Example: changing the monthly goal

- **GIVEN** the held preferences contain a monthly goal of 80,000 and the settings screen is open
- **WHEN** the user enters 90,000 in the monthly goal field
- **THEN** storage holds 90,000, and the overview's monthly goal is 90,000

#### Scenario: A dashboard refresh does not re-read settings

- **WHEN** the overview reads its data again because the user retries after a failed read
- **THEN** the orders are read again and the held preferences are left as they are

##### Example: reading the held preferences twice

- **GIVEN** a settings storage that records every read and holds JPY as the default currency, and the held preferences have been created from it
- **WHEN** the held default currency is read twice
- **THEN** both reads return JPY, and the storage has recorded one read of the default currency
