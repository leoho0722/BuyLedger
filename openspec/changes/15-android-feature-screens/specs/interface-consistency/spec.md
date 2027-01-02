## MODIFIED Requirements

### Requirement: The app launches on the overview tab

An ordinary launch of the app SHALL start on the overview tab. On iOS the app SHALL always launch on the overview tab; the tab selection SHALL NOT be persisted across launches. Navigation stacks and scroll positions are likewise not restored. On Android the selected tab and the back stacks SHALL be restored only when the system ended the app process and the user returns to the app, as defined by `android-app`; every other launch, including a launch after the user closed the app, SHALL start on the overview tab and SHALL NOT restore them.

#### Scenario: Relaunch returns to the overview tab

- **WHEN** the user selects any other tab, terminates the app, and launches it again
- **THEN** the overview tab is selected on launch

#### Scenario: First launch uses the default tab

- **WHEN** the app launches with no previously stored tab selection
- **THEN** the default tab is selected

#### Scenario: Returning to the Android app after the system ended its process

- **GIVEN** the campaigns tab of the Android app shows a campaign detail and the system ended the app process
- **WHEN** the user returns to the app
- **THEN** the campaigns tab is selected and the same campaign detail is shown
