## MODIFIED Requirements

### Requirement: The app does not force a global tint

The app SHALL NOT apply an explicit global tint and SHALL leave the accent color resource without color values, so system components keep the platform's default accent behavior. Custom components that need an accent visual SHALL take it from the LeoKit brand tokens, or from the palette, whose accent resolves to the system dynamic blue, and SHALL NOT use a hand-copied value.

#### Scenario: System components keep the default accent behavior

- **WHEN** any screen presents system components
- **THEN** their accent rendering follows the platform default, with no app-imposed tint

#### Scenario: Custom components take accent from LeoKit or the palette

- **WHEN** a custom component renders an accent visual
- **THEN** the color comes from a LeoKit brand token or from the palette's system dynamic blue, and no color value is copied by hand




---
