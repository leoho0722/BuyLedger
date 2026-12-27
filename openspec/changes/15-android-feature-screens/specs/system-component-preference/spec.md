## MODIFIED Requirements

### Requirement: System-provided capabilities are not reimplemented

An interface component SHALL NOT reimplement a capability that a system component already provides, unless the system component demonstrably cannot meet a stated requirement. Where a hand-built component exists for a capability the system provides, it SHALL be replaced by the system component and its source removed, so that it cannot be adopted again by a later implementer.

Reimplementation includes assembling a capability inline from primitive shapes, not only defining a named component for it. On iOS a determinate progress indicator drawn as a track and a fill inside a measuring container is a reimplementation, even though no reusable type was declared, and SHALL be replaced by the system progress view with the project's existing style extension.

On Android the components of LeoKit and Material 3 take the place of the system components, and a screen SHALL NOT rebuild a capability that they provide. When LeoKit lacks a color, a parameter or an accessibility behavior that a screen needs, the component SHALL live in the app design system, as `leokit-adoption` requires, and the reason SHALL be recorded in `apps/android/CLAUDE.md`. The search field and the progress bar in a color that LeoKit does not offer are such components. That progress bar MAY draw its own track and fill, SHALL be used only next to a text that states its value, and SHALL NOT be a separate element for assistive technology.

#### Scenario: Hand-built search field is replaced by the system presentation

- **WHEN** a screen of the iOS app presents a search entry point
- **THEN** it uses the system search presentation, and the hand-built search field type no longer exists in the iOS codebase

#### Scenario: Hand-built segmented control is removed

- **WHEN** the iOS codebase is searched for the hand-built segmented control type
- **THEN** no definition and no call site remain, and screens offering mutually exclusive view switching use the system segmented picker

#### Scenario: Hand-built progress bar is replaced by the system progress view

- **WHEN** a screen of the iOS app displays determinate progress
- **THEN** it uses the system progress view, and the progress value is exposed to assistive technology

#### Scenario: Inline progress drawing is also a reimplementation

- **WHEN** the iOS codebase is searched for a track-and-fill pair of shapes sized by a measuring container
- **THEN** no such construction remains, because each has been replaced by the system progress view with the project's style extension

#### Scenario: Decorative shapes remain permitted

- **WHEN** a shape is used purely as a background or clipping form for a label
- **THEN** it is not a reimplementation and is permitted, because it carries no capability the system provides

#### Scenario: A tinted progress bar on Android

- **WHEN** a screen of the Android app shows determinate progress in a color that LeoKit does not offer
- **THEN** it uses the progress bar of the app design system, TalkBack reads the value from the text next to it, and the screen draws no track and fill itself

---

### Requirement: Replaced components restore the behaviors their hand-built versions lacked

Replacing a hand-built component with its system counterpart SHALL restore the behaviors that the hand-built version did not provide. The replacement SHALL NOT be considered complete while any of those behaviors remains absent.

On Android the search field of the app design system SHALL show a clear button while it has text, which empties the text and shows the full result set again, and the action key of the keyboard SHALL be the search action, which hides the keyboard and keeps the text. It is a field of the screen and not a separate presentation, so it has no cancel control.

#### Scenario: Search presentation restores its full behavior set

- **WHEN** the user interacts with a search entry point of the iOS app
- **THEN** a cancel affordance is available, the return key reads as a search action, dictation is available, and the search field stays visible while the list scrolls

#### Scenario: Searching the order list on Android

- **GIVEN** the user typed `Mika` in the search field of the order list of the Android app
- **WHEN** the user activates the search key of the keyboard and then the clear button of the field
- **THEN** the search key hides the keyboard and keeps the text and the filtered list, and the clear button empties the text and shows the orders that match the remaining filters

#### Scenario: Progress view announces its value

- **WHEN** assistive technology focuses a progress indicator
- **THEN** the announcement includes the current progress value rather than only the surrounding text

#### Scenario: Settings rows restore press feedback

- **WHEN** the user presses a tappable row in settings
- **THEN** the row shows the standard press highlight and displays the system disclosure indicator
