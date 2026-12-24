## MODIFIED Requirements

### Requirement: Degraded launch blocks the normal interface

When the launch outcome is degraded, the app SHALL present a full-screen failure state and SHALL NOT render the normal navigation surfaces. The failure state SHALL state that the data cannot be opened, that the original data remains intact on the device, and that the user must not add or modify data. A migration state written by a newer build SHALL take precedence: the app SHALL then show the blocking screen that asks for a newer build instead of the failure state.

#### Scenario: Degraded launch shows only the failure screen

- **GIVEN** no migration state written by a newer build
- **WHEN** the app launches with a degraded outcome
- **THEN** the failure screen is the only content rendered and no tab bar or sidebar navigation element is present

#### Scenario: Healthy launch is never blocked

- **WHEN** the app launches with a healthy outcome
- **THEN** the failure screen is absent, and the normal interface renders unless the data migration has to finish first or blocks the launch

#### Scenario: Failure state is decided before first render

- **WHEN** the app launches with a degraded outcome
- **THEN** the failure screen is the first content presented, without an intermediate frame showing the normal interface
