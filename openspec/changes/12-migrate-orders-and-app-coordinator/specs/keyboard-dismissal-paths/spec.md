## MODIFIED Requirements

### Requirement: Focus state placement follows the existing project convention

The focused field SHALL be held on the platform, by the view that shows the field or by the platform object that hosts the store of the screen, so that the focus survives when the view is created again. It SHALL NOT be held by a shared store. A shared store SHALL NOT receive an intent that only reports a change of focus. A reusable component that communicates with its caller through closures SHALL hold its focus state locally or receive it from the hosting view.

#### Scenario: A screen backed by a shared store holds focus in its view

- **WHEN** an editing screen backed by a shared store declares its focused field
- **THEN** the view or the platform host of the store holds the field, and neither the state nor the intents of the shared store mention focus

#### Scenario: Closure-based component holds focus locally

- **WHEN** a reusable picker or editor component that communicates through closures declares its focus state
- **THEN** the state resides in the component itself
