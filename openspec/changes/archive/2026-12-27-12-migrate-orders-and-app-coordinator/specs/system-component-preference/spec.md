## MODIFIED Requirements

### Requirement: Deliberately retained hand-built structures provide the behaviors they forgo

Where a hand-built structure is deliberately retained instead of adopting its system counterpart, it SHALL provide the essential behaviors that the system counterpart would have supplied, except those explicitly recorded as accepted losses. A long scrollable collection SHALL build its rows lazily, so that presentation cost does not grow linearly with the number of items.

#### Scenario: Order sections are built lazily

- **WHEN** the order list renders a data set containing many date sections
- **THEN** sections outside the visible region are not built until they approach the viewport

#### Scenario: Card backgrounds remain intact

- **WHEN** a date section renders its card containing that day's order rows
- **THEN** the card's corner radius, border, and background enclose all of its rows completely, because each row draws the part of the card that matches its position in the section, so the card stays intact when its rows are built lazily

#### Scenario: Accepted losses remain out of scope

- **WHEN** the order list is reviewed against the behaviors a system list would provide
- **THEN** swipe actions and automatic separator alignment remain absent by decision, and their absence is not treated as a defect of this change

### Requirement: Replaced components restore the behaviors their hand-built versions lacked

Replacing a hand-built component with its system counterpart SHALL restore the behaviors that the hand-built version did not provide. The replacement SHALL NOT be considered complete while any of those behaviors remains absent.

#### Scenario: Search presentation restores its full behavior set

- **WHEN** the user interacts with a search entry point
- **THEN** a cancel affordance is available, the return key reads as a search action, dictation is available, and the search field stays visible while the list scrolls

#### Scenario: Progress view announces its value

- **WHEN** assistive technology focuses a progress indicator
- **THEN** the announcement includes the current progress value rather than only the surrounding text

#### Scenario: Settings rows restore press feedback

- **WHEN** the user presses a tappable row in settings
- **THEN** the row shows the standard press highlight and displays the system disclosure indicator




---
