## MODIFIED Requirements

### Requirement: Custom controls express disabled state visually

A button style that LeoKit or the app defines SHALL read the enabled state from the environment and render a visually distinguishable disabled appearance, except a style whose buttons are disabled only while the form that contains them is being saved. Apart from that exception, a disabled control SHALL NOT be visually identical to its enabled counterpart, because a control that does not respond while looking actionable gives the user no explanation.

#### Scenario: Disabled button is visually distinct

- **WHEN** a button using a LeoKit button style is disabled
- **THEN** its appearance differs recognizably from the same button in its enabled state

#### Scenario: Enabled button is unaffected

- **WHEN** a button using a LeoKit button style is enabled
- **THEN** its appearance is the enabled appearance of that style, including its pressed state




---
