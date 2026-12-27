## MODIFIED Requirements

### Requirement: A shared store and its parent communicate through defined channels

A shared store and the element that presents it SHALL communicate only through these channels: outputs of the store that the presenting element turns into navigation or into the actions of its parent; arguments given to the factory that creates the store; requests that the coordinator which owns the store sends once each as an intent through the host of the store, so that they also reach a store whose screen is not visible; data that the store observes through the shared queries; results of app-wide work that a shared queue delivers to the store, such as the result of a calendar reminder; and environment signals, such as returning to the foreground or a significant time change, that platform capabilities deliver to the store directly. Work that only the app-wide queue has to do, such as a calendar reminder, SHALL be requested by the store itself and SHALL NOT pass through a coordinator. After an element was removed from a navigation path or a presentation, the coordinator that owned it SHALL take the remaining outputs of its store, SHALL close the store once, and SHALL then handle those outputs.

#### Scenario: Selecting a customer

- **WHEN** the user taps a customer on the customers screen backed by a shared store
- **THEN** the store emits the selected customer output, the presenting element turns it into navigation to the order list, and the order list opens with the customer name as its search text

#### Scenario: A parent request is handled once

- **GIVEN** the campaign detail screen covers the campaign list, so the list is not visible
- **WHEN** the user saves the campaign form with a reminder
- **THEN** the store of the form requests the reminder exactly once, and one calendar reminder exists for the campaign

#### Scenario: Leaving a screen that still has an output

- **GIVEN** a pushed screen whose store has emitted an output that was not taken yet
- **WHEN** the user leaves the screen with the system back gesture
- **THEN** the coordinator handles the output once, and the store is closed once
