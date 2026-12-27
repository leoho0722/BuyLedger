## MODIFIED Requirements

### Requirement: Text scaling is not cancelled by shrink-to-fit

Informational text SHALL NOT rely on a minimum scale factor or a single-line limit as its means of fitting at large text sizes, because shrinking text cancels the user's size preference. At accessibility text sizes, such text SHALL be permitted to wrap and its container SHALL grow accordingly. A minimum scale factor is permitted only as a secondary adjustment at non-accessibility sizes, and SHALL NOT be the sole defense against overflow.

The only exception is an amount that already occupies a whole line of its own and has no other arrangement left to give it more width. Wrapping breaks such an amount between two digits, and the two halves read as two numbers. At accessibility text sizes such an amount SHALL stay on one line at its scaled size, and SHALL be reduced only as far as needed to fit the width, to no less than half of its scaled size. An amount that can move below its label, or whose columns can be stacked, SHALL be rearranged first.

#### Scenario: Net profit figure stays on one line

- **WHEN** the dashboard renders the net profit figure at an accessibility text size on a narrow device
- **THEN** the figure is shown completely on one line of its own, reduced only when its scaled size does not fit the width, and is neither truncated nor broken between two digits

#### Scenario: Key metric values stay on one line

- **WHEN** a key metric tile renders a long amount at an accessibility text size
- **THEN** the tiles are stacked in one column first, and the amount is fully readable on one line of its own

#### Scenario: Text that is not an amount keeps wrapping

- **WHEN** a label or a message does not fit one line at an accessibility text size
- **THEN** it wraps at its scaled size and its container grows, without a minimum scale factor or a line limit
