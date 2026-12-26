## MODIFIED Requirements

### Requirement: Fixed point dimensions scale with text size

Dimensions that must accommodate text SHALL scale with the text size rather than being fixed point values. This applies to container widths and heights sized around labels, to chart diameters carrying centered text, and to any font size specified as a raw point value rather than bound to a text style. An avatar is an exception when it is decorative, which means that assistive technologies skip it and that the full name is shown next to it in text that scales: it MAY keep a fixed size, and its initials SHALL then keep their size as well, so that they are not cut off.

#### Scenario: Heatmap weekday column accommodates its label

- **WHEN** the heatmap renders its weekday labels at an accessibility text size
- **THEN** the label column width accommodates the label without clipping

#### Scenario: Heatmap cell accommodates its numeral

- **WHEN** a heatmap cell renders its order count at an accessibility text size
- **THEN** the numeral is not clipped by the cell bounds

#### Scenario: Donut chart center text stays within the inner circle

- **WHEN** the donut chart renders at an accessibility text size
- **THEN** its diameter scales with the text size and the centered title and amount remain within the inner circle

#### Scenario: Raw point font sizes scale

- **WHEN** any element that previously specified a raw point font size renders after the user changes the system text size
- **THEN** its text size changes accordingly

#### Scenario: A decorative avatar at the largest text size

- **WHEN** the customers screen is rendered at the largest accessibility text size
- **THEN** the initials in the avatars are complete, and the customer names next to them are drawn at the scaled size
