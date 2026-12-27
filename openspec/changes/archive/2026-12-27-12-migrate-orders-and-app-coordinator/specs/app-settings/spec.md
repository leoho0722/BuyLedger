## MODIFIED Requirements

### Requirement: Settings are available from the first frame

The persisted preferences SHALL be read at launch and held for the whole process, so that the first rendered frame already reflects them, including the interface language and the overview's monthly goal. A screen SHALL receive the held preferences when it is created rather than load them afterwards. The settings screen SHALL be the only writer of the persisted preferences, and after each write the held preferences and every value that another screen or window derives from them SHALL be updated; refreshing another screen SHALL NOT re-read them from storage.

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
