## ADDED Requirements

### Requirement: The Android app collects telemetry only after the user agrees

A release build of the Android app SHALL collect the same kinds of records as the iOS app: the usage, crash and performance records that the SDKs produce on their own. The app SHALL NOT add its own events, user identifiers, custom traces or non-fatal errors to them. A debug build, the build variant that exists only to test the shrunk code, an automated test and a build without the identifiers of the Firebase app SHALL collect nothing.

While the user has not chosen or has declined, the app SHALL NOT start the telemetry SDKs, so that no crash handler is installed. When the user agreed in an earlier run, the app SHALL turn all three kinds of collection on before it creates the first activity, so that a crash during the launch is recorded; only when old crash reports still have to be deleted SHALL crash collection wait for that. When the user agrees while the app is in use, the app SHALL turn usage and crash collection on at once and SHALL keep performance collection off until the next launch.

When the user agrees while the app is in use, the app SHALL delete the usage records from before the consent before it turns usage collection on. The app SHALL delete the crash reports from before the consent before it turns crash collection on. When it cannot confirm the deletion, it SHALL NOT send a crash report during that run and SHALL try again on the next launch. When the user turns the collection off, all three kinds SHALL stop at once, and the usage records and the crash reports that have not started to be sent SHALL be deleted before their collection can start again. The app SHALL cancel the memory snapshots that the crash SDK asks the system for as soon as the SDK has started, because a snapshot contains the ledger and the key of the user. A failure of a telemetry SDK SHALL NOT keep the app from starting.

The app SHALL confirm that the consent is stored on the device before it takes effect. When storing it fails, the earlier choice SHALL stay in effect. Declining or withdrawing the consent SHALL always take effect, also when the new choice cannot be stored; then no earlier consent SHALL be left on the device, and the next launch SHALL ask again.

#### Scenario: The Android app is used before the choice or after declining

- **GIVEN** no choice is stored, or the user declined
- **WHEN** the Android app is started and the ledger is used
- **THEN** no telemetry SDK is started

#### Scenario: A debug build of the Android app

- **GIVEN** a debug build, a build that exists only to test the shrunk code, or a build without the identifiers of the Firebase app
- **WHEN** the app starts and the stored choice is that the user agreed
- **THEN** no telemetry SDK is started

#### Scenario: The Android app starts after the user has agreed

- **GIVEN** the user agreed in an earlier run and the crash collection setting of the SDK is on
- **WHEN** the Android app starts
- **THEN** usage, crash and performance collection are on before the launch continues, and no crash report is deleted

#### Scenario: The user agrees while using the Android app

- **GIVEN** usage records and a crash report from before the consent are on the device
- **WHEN** the user agrees
- **THEN** the usage records are deleted before usage collection starts, the crash report is deleted before crash collection starts, and performance collection stays off until the next launch

#### Scenario: The app is closed while old crash reports are being deleted

- **GIVEN** the user agreed and the process ended before the old crash reports were deleted
- **WHEN** the Android app starts again
- **THEN** the old crash reports are deleted before crash collection starts

#### Scenario: The user turns the collection off

- **GIVEN** the Android app collects records
- **WHEN** the user turns the collection off
- **THEN** usage, crash and performance collection stop at once, and the usage records and the crash reports that have not started to be sent are deleted

#### Scenario: The app runs out of memory while it collects records

- **GIVEN** the Android app collects records on a device with Android 17
- **WHEN** the app ends because it has no memory left
- **THEN** the system stores no memory snapshot in the directory of the app

#### Scenario: The user turns the collection off and the choice cannot be stored

- **GIVEN** the user agreed in an earlier run and the device has no space left to store a new choice
- **WHEN** the user turns the collection off and the app is started again later
- **THEN** the collection stops at once, the later launch does not start a telemetry SDK, and the app asks for the consent again

### Requirement: The Android app does not use an advertising identifier

The merged manifest of a release build of the Android app SHALL NOT contain a permission for the advertising identifier or for the attribution service of Android, and SHALL declare usage, crash and performance collection and the collection of the advertising identifier as disabled by default. The checks of the project and the command that builds the file for Google Play SHALL verify both, and SHALL fail with the name of the permission or of the setting.

#### Scenario: A library adds the advertising identifier permission

- **GIVEN** a library of the Android app declares the advertising identifier permission and the app does not remove it
- **WHEN** the file for Google Play is built
- **THEN** the build fails and names the permission

### Requirement: The Google Play data safety form matches the telemetry that the app sends

The documentation of the Android app SHALL list, for each kind of data in the Google Play data safety form, whether the app collects it, for which purpose, whether the user can decline and how it can be deleted. A change that adds a telemetry SDK or changes what is sent SHALL update that list in the same change, and the form SHALL be compared with the list before a production release.

#### Scenario: A change adds a telemetry library

- **WHEN** a change adds a telemetry library to the Android app
- **THEN** the same change updates the list for the data safety form

## MODIFIED Requirements

### Requirement: Usage, crash and performance records leave the device only after consent

The app SHALL ask the user once whether it may collect usage, crash and performance records, on a page shown after the launch preparation has finished and before the main content. A new installation and an update from a version without the page SHALL both be asked. While the app lock is on, the page SHALL appear only after the user has unlocked the app. The page SHALL state what is collected, that ledger content such as orders, customer names, amounts and photos is not collected, who processes the records and where the choice can be changed later. Its two answers SHALL have the same visual weight, neither SHALL be preselected, and the page SHALL NOT be dismissible without an answer.

No usage, crash or performance record SHALL leave the device before the user has allowed it. This requirement covers the records only; it does not state that the linked SDKs make no network request at all. A crash record that the SDK wrote while collection was not allowed SHALL be deleted instead of sent, and so SHALL the records that a version without this question left on the device, whether they are usage records, crash records or records waiting in the sending queue of the SDK. Verification of the app towards the backend SHALL NOT depend on the choice. After the user has allowed collection it SHALL start without a restart, except the performance records of the Android app, which start with the next launch.

The choice SHALL be stored on the device. When the app cannot store that the user allowed the collection, the collection SHALL NOT start and the page SHALL ask again. A choice against the collection SHALL take effect even when it cannot be stored.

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
- **THEN** the choice is stored, collection starts without a restart, apart from the performance records of the Android app, and the main content appears

#### Scenario: Declining keeps every feature available

- **WHEN** the user declines on the page
- **THEN** the main content appears with every feature available, collection stays off, and later launches do not ask again

#### Scenario: A choice that was not saved is asked again

- **WHEN** the user allows collection and the choice cannot be stored
- **THEN** collection does not start and the page is shown again

### Requirement: The choice about records can be changed in settings

The settings screen SHALL show a control with the stored choice, and changing it SHALL take effect without a restart, except that the performance records of the Android app start with the next launch when they were not allowed at launch. Turning it off SHALL stop collection at once. The records that are still on the device and that the app is able to remove SHALL be deleted, and a crash record SHALL be deleted before collection can start again. A record that an SDK has already prepared for sending MAY still be sent, and the text next to the control SHALL say so. Automatic performance measurement that was already installed MAY run until the next launch, provided that nothing it measures is kept or sent.

#### Scenario: Changing the choice in settings applies at once

- **GIVEN** the user allowed collection
- **WHEN** the user turns the control off in settings and turns it on again later
- **THEN** collection stops at the first change, the usage records and the crash records that the SDK has not prepared for sending are deleted, and collection starts again at the second change, each without a restart
