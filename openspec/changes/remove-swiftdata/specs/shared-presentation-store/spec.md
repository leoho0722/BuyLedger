## MODIFIED Requirements

### Requirement: Resident shared stores exist only while the ledger is ready

The shared stores of the resident tabs of a window SHALL be created when the shared session reports that the ledger is ready, or when the window opens after that, and SHALL NOT exist in any other launch phase, because the shared database is not open before that. Receiving ready again SHALL NOT replace the stores, and when the session leaves ready or the window is closed, each store SHALL be closed exactly once. Once the ledger is ready, the shared session store SHALL ignore every later result of the launch preparation during the same launch, so that no open screen loses its database.

#### Scenario: The gate is not ready yet

- **GIVEN** a launch that is still preparing the ledger
- **WHEN** the app coordinator of a window is created
- **THEN** no resident store exists

#### Scenario: The gate becomes ready twice

- **WHEN** the launch gate becomes ready and ready is received a second time
- **THEN** each resident store has been created once and is still open

#### Scenario: Work after the launch

- **GIVEN** a launch whose ledger is ready
- **WHEN** the files of the removed SwiftData store are deleted, and the launch preparation then reports that it is preparing or needs a decision
- **THEN** the launch phase stays ready

---
### Requirement: The platform coordinators own navigation and launch presentation

On iOS, each window SHALL have its own observable app coordinator that owns the selected tab and one coordinator per tab, and one app session per process SHALL own the single session store, which covers the launch, the app lock and a database that cannot be opened, and SHALL be shared by every window; opening another window SHALL NOT run the launch preparation again and SHALL NOT ask for another authentication. Each app coordinator SHALL present the phase of the shared session, and each tab coordinator SHALL own the navigation path and the presentation queue of its tab and the store handles of the elements it presents. Shared stores SHALL express navigation only as outputs that name a destination from a destination vocabulary declared in shared code, and the coordinators SHALL decide how to present it; the only exception is the AI summary, which the order list asks for with an output that carries the prepared prompt, provider and model, because it is a sheet over the same tab and its content does not belong in the vocabulary. Selecting a row of a list whose selection the platform shows, such as the order list, SHALL go to the coordinator directly and SHALL use the same function as every other source of that destination. The session store SHALL map the result of a platform launch preparation capability to the launch phase. The settings screen SHALL NOT offer a data migration entry on any platform. Accessibility identifiers used by UI tests SHALL stay unchanged.

#### Scenario: Opening an order from the list

- **WHEN** the user taps an order in the order list
- **THEN** the orders coordinator shows the detail of that order through the function that it also uses for an order opened from another tab

#### Scenario: Opening the settings from the order list

- **GIVEN** the AI summary is turned off, and another tool is open in the More tab
- **WHEN** the user asks for a summary and chooses to go to the settings
- **THEN** the store emits the settings destination, and the app coordinator shows the settings screen in the More tab through the operation that every destination uses

#### Scenario: Launching with app lock enabled

- **GIVEN** app lock is enabled
- **WHEN** the app launches
- **THEN** the session store reports that the content is locked and the app coordinator shows the app lock screen before the normal interface

#### Scenario: A second window opens after launch

- **WHEN** a second window opens while the first window shows the normal interface
- **THEN** the second window shows the normal interface without running the launch preparation again and without another authentication

#### Scenario: One unlock serves every window

- **WHEN** the app returns to the foreground with two windows while the app lock is on, and the user authenticates once
- **THEN** both windows return to the normal interface

#### Scenario: The ledger is available

- **WHEN** the launch preparation reports that the ledger is available
- **THEN** the session store goes to the normal interface, and the settings screen shows no data migration entry

#### Scenario: Two windows on iPad

- **WHEN** the user opens the order edit form in two windows
- **THEN** each window's coordinators hold their own edit store, and closing one form closes only that store
