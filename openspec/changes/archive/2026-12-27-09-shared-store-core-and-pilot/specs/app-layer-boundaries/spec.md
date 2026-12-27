## ADDED Requirements

### Requirement: A screen backed by a shared store is hosted by its parent feature

During Phase 4, a TCA parent feature SHALL present a migrated screen through an element whose only state is the handle of the shared store of that screen. The parent SHALL obtain the store through a dependency when it places the element, and creating the root state SHALL NOT create a store. Outputs SHALL reach the parent as delegate actions of the element; outputs that are still waiting when the element is removed SHALL reach it as the parent's own actions instead, because the element no longer exists. Both ways SHALL use the same conversion from an output to a parent action. Requests from the parent SHALL reach the store only as intents that the parent sends through the host of the element. The hosting code that all screens share SHALL NOT refer to a feature or to a facade of a feature, and its parts that need TCA SHALL be kept apart from the rest. A shared store SHALL reach storage only through the shared data module and platform capabilities only through platform bindings.

#### Scenario: Selecting a customer from the customers screen

- **WHEN** the user taps the customer `Amy` on the customers screen
- **THEN** the More feature receives the output as a delegate action of the element and sends its existing customer selected delegate action with `Amy`

#### Scenario: The element is removed with a waiting output

- **GIVEN** the customers screen whose selected customer output has not been taken
- **WHEN** the element is removed from the More stack in the same moment
- **THEN** the root receives the customer selected action of the More feature once, which is the action that a delivered output leads to, and no action is sent to the removed element

#### Scenario: Creating the root state

- **WHEN** a test creates the root state without overriding the store dependency of any screen
- **THEN** no shared store is created and the test does not fail

## MODIFIED Requirements

### Requirement: Feature actions are grouped by who is allowed to send them

A feature's actions SHALL be grouped by their sender. User interactions SHALL form one group that only the feature's own views send. Results meant for the parent SHALL form a delegate group that only the feature's own reducer sends. Responses from the feature's own effects SHALL be separate cases that only those effects send, and one request's success and failure SHALL be a single response case carrying the outcome rather than two cases. Work whose timing the parent owns — such as loading at launch, or applying a write that another feature requested — SHALL be asked through a request group that only the parent sends and the child's reducer handles; any result of that work the parent must act on, such as a failure to present, SHALL come back through the child's delegate group, while a result the parent only observes through shared state needs no delegate. An element that hosts a shared store has no reducer logic of its own, so its container view SHALL be the only view that sends delegate actions: one for each output that it takes from the store. A request SHALL NOT stand in for one of the child's user interactions, and this applies to children with or without a view.

A parent feature SHALL NOT send a child feature's user-interaction actions and SHALL NOT react to them; it SHALL react only to the child's delegate actions. When a parent needs a child to hold data from the moment it exists, such as settings read at launch, that data SHALL be supplied when the child's state is constructed rather than by sending the child an action afterwards. When a child needs the parent to do something, such as loading orders its screen depends on, it SHALL ask through a delegate action that the parent forwards.

This convention SHALL be enforced by a source scan over the features that have adopted it. The set of adopted features SHALL be listed explicitly and SHALL only grow, except that a feature that a shared store replaces leaves it in the same change; an adopted view SHALL NOT be exempted except through a named allowlist entry that states why and when it is removed.

#### Scenario: A view only sends user-interaction actions

- **WHEN** a view of an adopted feature sends an action to its store
- **THEN** the action is in the feature's user-interaction group, and form values and focus are written through the store's bindings rather than by constructing binding actions by hand

##### Example: dismissing the keyboard on the exchange rate screen

- **GIVEN** the amount field has focus
- **WHEN** the user taps the keyboard's done button
- **THEN** the view writes `false` to the store's focus binding and sends no hand-built binding action

#### Scenario: A retry is its own user interaction

- **WHEN** the user taps a retry control on a screen whose initial load failed
- **THEN** the view sends a retry interaction, not the action that represents the screen appearing

##### Example: exchange rate retry

- **GIVEN** the latest-rate request failed and the retry control is shown
- **WHEN** the user taps retry
- **THEN** the exchange rate feature receives `.view(.retryTapped)`, not `.view(.task)`

#### Scenario: A parent does not send a child's user-interaction action

- **WHEN** the root feature needs the settings feature to hold the persisted settings
- **THEN** the persisted settings are held by the root state from launch and supplied when the settings state is constructed, and no action is sent to the settings feature to load them

##### Example: launch with stored settings

- **GIVEN** English is stored as the interface language
- **WHEN** the root feature handles its launch action
- **THEN** no settings action is received, the root state's preferences already hold English, and the settings state is built from them when the settings screen is pushed

#### Scenario: A child asks its parent through a delegate

- **WHEN** the insights screen appears and needs the reference data and the orders it analyses to be loaded
- **THEN** the insights feature emits a delegate action, and the root feature forwards it to the existing loads, without intercepting the insights feature's appearance action

##### Example: insights screen appears

- **GIVEN** the user selects the insights tab
- **WHEN** the screen sends `.view(.task)`
- **THEN** the insights feature emits `.delegate(.refresh)`, and the root feature sends `.more(.catalogLoadRequested)` once, after which the orders are loaded

#### Scenario: A parent asks a child through a request action

- **WHEN** the root feature handles its launch action
- **THEN** it sends the orders and campaigns containers a load request from their request groups, each container's reducer starts the load, and no user-interaction action of either container is sent

##### Example: launch requests

- **GIVEN** the app has just launched
- **WHEN** the root feature receives `.view(.task)`
- **THEN** it sends `.orders(.loadRequested)` and `.campaigns(.loadRequested)`, and neither `.orders(.view(.task))` nor `.campaigns(.view(.task))` is sent

#### Scenario: A parent does not react to a child's alert action

- **WHEN** the user chooses an alert button whose effect belongs to another feature
- **THEN** the child feature turns the choice into a delegate action, and the parent reacts only to that delegate, not to the child's alert action

##### Example: opening AI settings from the orders screen

- **GIVEN** the AI summary is turned off and the orders screen shows the alert explaining it
- **WHEN** the user taps the alert button that opens settings
- **THEN** the orders feature emits `.delegate(.aiSettingsRequested)`, and the root feature selects the More tab with exactly one settings screen pushed, without matching the orders feature's alert action

#### Scenario: One request has one response case

- **WHEN** an exchange rate request completes, successfully or not
- **THEN** a single response action carrying the result is received, and the failure message is derived from the error inside the reducer

##### Example: transport failure

- **GIVEN** the exchange rate client fails with a transport error
- **WHEN** the screen loads
- **THEN** `.ratesResponse(.failure)` is received and the error message shown is the existing transport-failure text

#### Scenario: The scan detects a view sending a non-interaction action

- **WHEN** an adopted feature's view is temporarily changed to send a binding action it constructs by hand
- **THEN** the scan fails, naming the file and the offending send, and it passes again once the change is reverted

#### Scenario: The scan detects a parent sending a child's interaction

- **WHEN** a reducer is temporarily changed to send a child feature's user-interaction action
- **THEN** the scan fails, and it passes again once the change is reverted

##### Example: sends the scan classifies

| Source fragment | Checked as | Result |
| --------------- | ---------- | ------ |
| `await store.send(.view(.task)).finish()` in an adopted view | view send | allowed |
| `store.send(` followed on the next line by `.view(.retryTapped))` | view send | allowed |
| `store.send(.binding(.set(\.isFocused, false)))` in an adopted view | view send | violation |
| `store.send(.delegate(.campaignTapped(name)))` in an adopted view | view send | violation |
| `return .send(.view(.task))` inside a feature's own reducer | reducer send | allowed |
| `.send(.settings(.view(.task)))` inside the root reducer | reducer send | violation |
| `case .insights(.view(.task)):` inside the root reducer | reducer match | violation |
| `.send(.orders(.loadRequested))` inside the root reducer | reducer send | allowed |
| `.send(.orders(.view(.task)))` inside the root reducer | reducer send | violation |

#### Scenario: An exemption is explicit and temporary

- **WHEN** an adopted view still sends a child action whose owner has not yet adopted the convention
- **THEN** that send is permitted only by an allowlist entry naming the view, the action, and the step that removes it

#### Scenario: An unused exemption fails the scan

- **WHEN** an allowlist entry no longer matches any send in its view
- **THEN** the scan fails, so that a stale exemption cannot remain as a loophole
