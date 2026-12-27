## MODIFIED Requirements

### Requirement: Bars are not imitated with opaque backgrounds

On iOS a region carrying navigation or controls SHALL NOT be given an opaque background color and a separator line in imitation of a system bar. Scrollable content SHALL extend beneath such a region rather than stopping at its edge. Where a hand-drawn bar exists, it SHALL either be replaced by the system bar that carries its title and actions, or be given a system material so that content passes beneath it.

On Android the title bar of a screen SHALL be the app bar of LeoKit, or the app bar of Material 3 with the colors of the LeoKit theme when the text size needs a taller bar, and SHALL NOT be drawn by hand. The opaque background is the standard appearance of these bars and not an imitation, and scrollable content MAY stop at their lower edge.

#### Scenario: Order detail content extends beneath its title region

- **GIVEN** the iOS app
- **WHEN** the user scrolls the order detail content
- **THEN** the content passes beneath the title region rather than stopping at a separator line

#### Scenario: Title and actions are carried by system presentation

- **GIVEN** the iOS app
- **WHEN** the order detail pane presents the customer name and its action menus
- **THEN** they are carried by the system navigation presentation, or by a region using a system material, and not by an opaque hand-drawn bar

#### Scenario: The title bar of a screen on Android

- **WHEN** a screen of the Android app presents its title and actions
- **THEN** they are carried by the app bar of LeoKit, or by the app bar of Material 3 at a text size that needs a taller bar, and not by a bar that the screen draws itself
