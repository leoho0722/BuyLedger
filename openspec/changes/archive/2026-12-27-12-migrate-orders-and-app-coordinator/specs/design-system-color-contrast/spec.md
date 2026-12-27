## MODIFIED Requirements

### Requirement: Semantic tones expose separate text and graphic colors

The semantic tone type SHALL expose distinct colors for text usage and for graphic usage, and SHALL NOT expose a single color that serves both. Specifically it SHALL provide: a surface text color for text drawn on a card or row background, a soft background color paired with that text color, an indicator color for purely graphic elements such as status dots and progress bars, and an on-indicator text color for text drawn on top of a filled indicator background. The previously combined foreground accessor SHALL be removed so that existing call sites fail to compile until each one is explicitly reassigned to the correct track.

#### Scenario: Status pill draws text and dot from different tracks

- **WHEN** a status pill renders a tone with both a label and a status dot
- **THEN** the label color comes from the surface text track, the dot color comes from the indicator track, and the pill background comes from the soft background track

#### Scenario: Text on a filled background uses the on-indicator track

- **WHEN** text is drawn on a background filled with the indicator color of a tone
- **THEN** the text color comes from the on-indicator track

#### Scenario: Combined foreground accessor is gone

- **WHEN** the codebase is searched for the removed combined foreground accessor
- **THEN** no call site remains, and the project builds for both iOS and iPadOS




---
