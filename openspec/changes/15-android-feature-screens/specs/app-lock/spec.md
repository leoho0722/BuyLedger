## MODIFIED Requirements

### Requirement: The unlock prompt names the device's biometric method

The lock screen's unlock control and the settings screen's protection control SHALL both name the specific biometric method the device supports rather than a generic label, so the wording matches what the device is actually capable of. On iOS the name SHALL be Face ID or Touch ID. On Android the text SHALL name the fingerprint when the device has a fingerprint reader, SHALL name the face when face recognition is its only biometric hardware, and SHALL NOT use the names Face ID and Touch ID. When the device has no biometric hardware available, a neutral label SHALL be shown instead of an empty or malformed string; enabling protection through the device passcode alone remains possible, so this fallback is a real, reachable state and not a theoretical one.

The settings screen's naming does not depend on whether protection is currently turned on: the device's biometric method is a fixed hardware property, not a consequence of the setting, so the wording is correct both before and after the user turns protection on.

#### Scenario: Device supports Face ID

- **WHEN** the lock screen is shown on a device whose available biometric method is Face ID
- **THEN** the unlock control's label names Face ID

#### Scenario: Device supports Touch ID

- **WHEN** the lock screen is shown on a device whose available biometric method is Touch ID
- **THEN** the unlock control's label names Touch ID

#### Scenario: No biometric hardware available

- **WHEN** the lock screen is shown on a device with no biometric hardware available
- **THEN** the unlock control shows a neutral label that names no specific biometric method

#### Scenario: Settings screen names Face ID

- **WHEN** the settings screen's protection control is shown on a device whose available biometric method is Face ID
- **THEN** the control's toggle label and description both name Face ID, whether or not protection is currently turned on

#### Scenario: Settings screen names Touch ID

- **WHEN** the settings screen's protection control is shown on a device whose available biometric method is Touch ID
- **THEN** the control's toggle label and description both name Touch ID, whether or not protection is currently turned on

#### Scenario: Settings screen falls back to a neutral label

- **WHEN** the settings screen's protection control is shown on a device with no biometric hardware available
- **THEN** the control's toggle label and description show a neutral wording that names no specific biometric method

#### Scenario: An Android device with a fingerprint reader

- **WHEN** the lock screen and the protection control of the settings screen are shown on an Android device that has a fingerprint reader
- **THEN** both name the fingerprint, and neither text contains Touch ID or Face ID

#### Scenario: An Android device with face recognition only

- **WHEN** the lock screen is shown on an Android device whose only biometric hardware is face recognition
- **THEN** the unlock control names the face, and its text contains neither Touch ID nor Face ID
