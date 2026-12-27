## MODIFIED Requirements

### Requirement: Persistence bootstrap failure is recorded as a fault-level diagnostic

On iOS the app SHALL record persistence bootstrap failures through the unified logging system at fault level, with the error description marked as publicly readable so it survives in release builds. On Android the app SHALL record in the system log, also in release builds, that the ledger is damaged or could not be opened at launch, with the kind of the failure and, when an exception caused it, the type of that exception; it SHALL NOT record the message of the exception, because the message can contain content of the ledger. On both platforms diagnostic messages SHALL NOT contain order, customer, or other user-entered content. On iOS crash-reporting upload SHALL be performed through an injectable client and SHALL occur only after crash reporting has been configured. The Android app SHALL write these failures to the system log only and SHALL NOT send them with its crash reports.

#### Scenario: Failure is readable in a release build

- **WHEN** the persistence bootstrap fails on a release build of the iOS app
- **THEN** a fault-level log entry is emitted whose error description is readable rather than redacted

#### Scenario: Failure is readable in a release build of the Android app

- **WHEN** a release build of the Android app finds at launch that the ledger is damaged or cannot be opened
- **THEN** the system log has an entry with the kind of the failure and, when an exception caused it, the type of that exception, and the entry contains no content of the ledger

#### Scenario: Diagnostics are not uploaded before crash reporting is configured

- **GIVEN** the iOS app
- **WHEN** the persistence bootstrap fails during app initialization
- **THEN** no crash-reporting call is made until the launch configuration step has configured crash reporting

#### Scenario: Diagnostic upload is injectable

- **GIVEN** the iOS app
- **WHEN** tests exercise the failure path
- **THEN** the crash-diagnostics client is replaced with a no-op implementation and no external service is contacted
