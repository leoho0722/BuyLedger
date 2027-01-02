## MODIFIED Requirements

### Requirement: A privacy manifest ships with the application

The application SHALL include a privacy manifest declaring every required-reason API it uses together with the reason code, and declaring the data categories collected by the telemetry SDKs and the app verification SDK it links along with their tracking domains. The manifest SHALL be present in the built product, not merely in the source tree.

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
