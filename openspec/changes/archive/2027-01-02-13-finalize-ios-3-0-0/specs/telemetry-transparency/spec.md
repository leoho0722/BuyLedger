## ADDED Requirements

### Requirement: Usage, crash and performance records leave the device only after consent

The app SHALL ask the user once whether it may collect usage, crash and performance records, on a page shown after the launch preparation has finished and before the main content. A new installation and an update from a version without the page SHALL both be asked. While the app lock is on, the page SHALL appear only after the user has unlocked the app. The page SHALL state what is collected, that ledger content such as orders, customer names, amounts and photos is not collected, who processes the records and where the choice can be changed later. Its two answers SHALL have the same visual weight, neither SHALL be preselected, and the page SHALL NOT be dismissible without an answer.

No usage, crash or performance record SHALL leave the device before the user has allowed it. This requirement covers the records only; it does not state that the linked SDKs make no network request at all. A crash record that the SDK wrote while collection was not allowed SHALL be deleted instead of sent, and so SHALL the records that a version without this question left on the device, whether they are usage records, crash records or records waiting in the sending queue of the SDK. Verification of the app towards the backend SHALL NOT depend on the choice.

The choice SHALL be stored with the other preferences. When it cannot be stored, it SHALL NOT take effect and the page SHALL ask again.

#### Scenario: The first launch asks before anything is collected

- **GIVEN** no choice is stored
- **WHEN** the launch preparation finishes
- **THEN** the page asking for consent is shown instead of the main content, and collection stays off for every telemetry SDK

#### Scenario: A version that collected before is updated

- **GIVEN** an earlier version of the iOS app collected records without asking, the crash SDK has stored that collection is on, and usage records, a crash record and queued performance records are waiting on the device
- **WHEN** the updated app launches and no choice is stored
- **THEN** collection is already off when the crash SDK starts, and the usage records, the crash record and the queued records are deleted instead of sent

#### Scenario: The app lock comes before the question

- **GIVEN** no choice is stored and the app lock is on
- **WHEN** the app launches and the user then unlocks it
- **THEN** the lock screen is shown first, and the page appears after the unlock

#### Scenario: Allowing starts collection at once

- **WHEN** the user allows collection on the page
- **THEN** the choice is stored, every telemetry SDK starts collecting without a restart, and the main content appears

#### Scenario: Declining keeps every feature available

- **WHEN** the user declines on the page
- **THEN** the main content appears with every feature available, collection stays off, and later launches do not ask again

#### Scenario: A choice that was not saved is asked again

- **WHEN** the user allows collection and the choice cannot be stored
- **THEN** collection does not start and the page is shown again

### Requirement: The choice about records can be changed in settings

The settings screen SHALL show a control with the stored choice, and changing it SHALL take effect without a restart. Turning it off SHALL stop collection at once. The records that are still on the device and that the app is able to remove SHALL be deleted, and a crash record SHALL be deleted before collection can start again. A record that an SDK has already prepared for sending MAY still be sent, and the text next to the control SHALL say so. Automatic performance measurement that was already installed MAY run until the next launch, provided that nothing it measures is kept or sent.

#### Scenario: Changing the choice in settings applies at once

- **GIVEN** the user allowed collection
- **WHEN** the user turns the control off in settings and turns it on again later
- **THEN** collection stops at the first change, the usage records and the crash records that the SDK has not prepared for sending are deleted, and collection starts again at the second change, each without a restart

### Requirement: The privacy policy can be opened from the app

The page that asks for the consent and the privacy section of the settings SHALL each offer a link that opens the published privacy policy in the browser, at the part written in the language of the app. Opening the policy from the page SHALL NOT count as an answer.

#### Scenario: The policy is opened before answering

- **GIVEN** the page that asks for the consent is shown
- **WHEN** the user opens the privacy policy and returns to the app
- **THEN** the page is still shown and no choice is stored

#### Scenario: The policy opens in the language of the app

- **WHEN** the user opens the privacy policy from the app
- **THEN** the browser opens the Chinese part when the app is in Traditional Chinese, and the English part when it is in English

### Requirement: The setting that turns on the AI summary names what is sent and the recipient

The AI summary SHALL be off until the user turns it on in the settings. Next to that toggle, before it is turned on, the settings page SHALL name the AI provider that receives the data, enumerate the fields that a summary request sends, and state that customer names, notes and photos are not sent. The fields SHALL be the same as those named by the disclosure of the summary sheet.

#### Scenario: The setting names the recipient before it is turned on

- **WHEN** the user opens the settings page and the AI summary has never been turned on
- **THEN** the toggle is off, and the text below it names Anthropic and the category, product name, quantity, unit price and currency of the filtered items, and says that customer names, notes and photos are not included

## MODIFIED Requirements

### Requirement: A privacy manifest ships with the application

The application SHALL include a privacy manifest declaring every required-reason API it uses together with the reason code, and declaring the data categories collected by the telemetry SDKs and the app verification SDK it links along with their tracking domains. The manifest SHALL also declare data that the application sends to another third-party service when that service keeps the data for longer than answering the request takes. The manifest SHALL be present in the built product, not merely in the source tree.

#### Scenario: Manifest is present in the built product

- **WHEN** a release build is produced and its contents are inspected
- **THEN** the privacy manifest is present inside the application bundle

#### Scenario: Required-reason API usage is declared

- **WHEN** the manifest is inspected
- **THEN** it declares the user-defaults API category with a reason code, because the application reads and writes user defaults to persist settings

#### Scenario: Declared collection matches the linked SDKs

- **WHEN** the set of linked telemetry or app verification SDKs changes
- **THEN** the manifest's declared data categories and tracking domains are updated in the same change

#### Scenario: App verification data is declared

- **GIVEN** the application links App Check with the App Attest provider, which sends attestation objects and the Firebase user agent to Firebase
- **WHEN** the manifest is inspected
- **THEN** it declares the device identifier and the other diagnostic data categories with the app functionality purpose, both as not linked to the user and not used for tracking

#### Scenario: Data that the AI provider keeps is declared

- **WHEN** the manifest is inspected
- **THEN** it declares other user content for app functionality, neither linked to the user nor used for tracking, because the AI provider keeps the product details of a summary request after answering it

### Requirement: Telemetry configuration reflects actual behaviour

The mechanism used to control telemetry collection SHALL be one that the platform actually honours. A configuration value that the platform ignores SHALL NOT be relied upon or left in place implying an effect it does not have.

Analytics, crash and performance collection on this platform is governed by keys in the application's own information property list and by a runtime setting of each SDK that persists and overrides them; a value in the services configuration file does not govern it. The property list SHALL declare all three as disabled, so that nothing is collected before a choice exists, and the runtime setting of each SDK SHALL be applied from the stored choice on every launch. Performance instrumentation SHALL be configured before the telemetry framework is initialised, because instrumentation that has been installed can only be removed by the next launch.

#### Scenario: Telemetry collection follows the stored choice

- **WHEN** the application launches
- **THEN** the runtime setting of each of the three linked SDKs is applied from the stored choice, and is applied as disabled when no choice is stored

#### Scenario: A misleading configuration value is not left in place

- **WHEN** the configuration is inspected
- **THEN** no value remains that appears to disable collection while having no effect on this platform

#### Scenario: Usage records carry only the identifier of this installation

- **GIVEN** the analytics SDK collects the vendor identifier, which all apps of one developer share, when no advertising identifier is available
- **WHEN** the property list is inspected
- **THEN** it disables the collection of the vendor identifier

#### Scenario: Performance instrumentation is configured before initialisation

- **WHEN** the application launches
- **THEN** the performance instrumentation setting is applied before the telemetry framework is initialised

### Requirement: Migration summaries sent off device carry no personal content

When an import attempt or a switch attempt ends and the user has allowed the collection of records, the app SHALL record at most one non-fatal report for that attempt; without that consent it SHALL record none. The report of an import SHALL contain only the outcome code, the duration in whole seconds, the record count of each entity, the code and count of each issue kind, and the app version. The report of a switch SHALL contain only the outcome code, the duration in whole seconds and the record count of each entity, and no record count when the stores were not compared. Neither report SHALL contain customer names, notes, amounts, reference data names, order identifiers, photo content or a checksum.

#### Scenario: Reporting a completed import

- **GIVEN** a completed import of data that includes the customer name `Wang Xiaoming`
- **WHEN** the migration summary is recorded through an injected telemetry recorder
- **THEN** the recorded keys are limited to the listed fields and no recorded value contains `Wang Xiaoming` or any order identifier

#### Scenario: Reporting an aborted import

- **GIVEN** an import aborted because of a duplicate order identifier
- **WHEN** the migration summary is recorded
- **THEN** the report carries the outcome code and the `duplicateOrderID` count of 1, and not the identifier

#### Scenario: Nothing is recorded without consent

- **GIVEN** the user has not allowed the collection of records
- **WHEN** an import or a switch ends, or the SwiftData store cannot be opened
- **THEN** no report and no diagnostic message is recorded

#### Scenario: Reporting a switch

- **GIVEN** a SwiftData store with one order and one category
- **WHEN** the switch completes and its summary is recorded through an injected telemetry recorder
- **THEN** the recorded keys are the outcome code, the duration in whole seconds and one record count for each entity, with 1 for orders and categories and 0 for every other entity

## REMOVED Requirements

### Requirement: Shadow comparison reports carry no personal content

**Reason**: No shadow comparison runs after the write-back stops, so no such report is recorded.

**Migration**: Migration summaries of the import and the switch keep the rules of "Migration summaries sent off device carry no personal content".
