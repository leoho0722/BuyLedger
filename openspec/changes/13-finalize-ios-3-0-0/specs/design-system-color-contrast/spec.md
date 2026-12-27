## RENAMED Requirements

FROM: ### Requirement: Tone colors are defined as named asset catalog resources
TO: ### Requirement: Colors that neither LeoKit nor the system provides are named asset catalog resources

FROM: ### Requirement: Avatar initials remain legible across all generated hues
TO: ### Requirement: Avatars use one neutral background next to the full customer name

## REMOVED Requirements

### Requirement: Semantic tones expose separate text and graphic colors

**Reason**: The tone type of the app design system and the pill components that used it are removed. Every badge is drawn with the LeoKit badge, which picks its text and background colors from one badge tone, so the app no longer has separate color tracks to keep apart.

**Migration**: Map a status or a rank to a LeoKit badge tone in the style type of its feature and draw it with the LeoKit badge. The contrast of every badge tone is covered by "Informational text meets the 4.5:1 contrast floor".

## MODIFIED Requirements

### Requirement: Informational text meets the 4.5:1 contrast floor

All text that carries information SHALL reach a contrast ratio of at least 4.5:1 against the background it is actually composited over, in light appearance, dark appearance, and each appearance's increased-contrast variant. Text color SHALL NOT be dimmed with opacity as a means of expressing visual hierarchy where doing so drops the result below the floor.

Informational secondary text SHALL obtain its color from the palette's secondary label rather than from the system secondary color. On a screen that has adopted LeoKit as defined by `leokit-adoption`, the secondary text token of LeoKit MAY be used instead when it meets this floor in every appearance named above. The system value reaches only about 3.4:1 in light appearance and therefore does not meet this floor. This applies to the explanatory footers of forms and lists as well: a footer that states a rule, such as how a total is computed, carries information and is not exempt. The description of the system's content unavailable view, which the empty states and the load failure view use, is drawn by the system and MAY keep the system color, because the view offers no way to set it. The palette's secondary label is itself a static palette member that call sites name directly; there SHALL be no separate shorthand for it, so no second definition can diverge from the value that the contrast assertions measure.

A badge that names a status, a category or a rank SHALL be drawn with the LeoKit badge, which picks its text and background colors from one badge tone, and a screen SHALL NOT choose these colors itself. The text of every badge tone SHALL meet this floor against the background of that tone composited over the card surface.

A graphic element SHALL reach at least 3:1 only when it is the sole carrier of its meaning — progress bar fills and chart marks are such elements. A graphic that merely restates information already given by an adjacent text label is decorative, SHALL NOT be held to the 3:1 floor, and SHALL be hidden from assistive technology. The status dot inside a status badge is decorative in this sense: the badge always renders a text label naming the same state, which is itself the non-color indicator that the platform guidelines require.

Non-informational glyphs, such as a disclosure indicator, are not held to this floor and MAY keep their system color.

#### Scenario: Decorative status dot is exempt and hidden

- **WHEN** a status badge renders its dot alongside its text label
- **THEN** the dot is not held to the 3:1 floor, and assistive technology announces the label alone

#### Scenario: Badge text is legible in every tone

- **WHEN** a badge renders any of the LeoKit badge tones in light or dark appearance
- **THEN** the contrast of its text against the badge background is at least 4.5:1

##### Example: badge tones of LeoKit 0.3.0 over the card surface

| Tone | Light | Dark | Required |
| ---- | ----- | ---- | -------- |
| neutral | 6.49:1 | 6.51:1 | at least 4.5:1 |
| brand | 8.12:1 | 9.17:1 | at least 4.5:1 |
| success | 6.70:1 | 9.01:1 | at least 4.5:1 |
| warning | 7.28:1 | 9.63:1 | at least 4.5:1 |
| danger | 6.68:1 | 8.61:1 | at least 4.5:1 |
| count | 5.72:1 | 6.54:1 | at least 4.5:1 |

#### Scenario: Customer rank badge is legible at every rank

- **WHEN** the customer list renders rank badges for first, second, and third-or-later positions
- **THEN** each badge's numeral reaches at least 4.5:1 against that badge's own background

#### Scenario: Increased contrast is honored

- **WHEN** the system increased-contrast setting is enabled in either appearance
- **THEN** every badge tone and every LeoKit token combination in use still meets the applicable floor

#### Scenario: Secondary informational text uses the palette, not the system value

- **WHEN** the sources are searched for the system secondary color applied to text
- **THEN** none is found, because every such call site names the palette's secondary label member or, on a screen that has adopted LeoKit, the secondary text token of LeoKit

#### Scenario: Form and list footers are held to the floor

- **WHEN** a form or list section footer states a rule such as how a total is computed
- **THEN** its text reaches at least 4.5:1, using the palette's secondary label or the secondary text token of LeoKit rather than the system value

#### Scenario: The secondary label has a single definition

- **WHEN** the sources are searched for definitions of the secondary label color
- **THEN** exactly one is found, the palette member, and the contrast assertions measure that member

### Requirement: Colors that neither LeoKit nor the system provides are named asset catalog resources

A color that neither LeoKit nor the system color APIs provide, such as the two ends of the hero card gradient and the depth levels of the order heatmap, SHALL be defined as a named color resource in the asset catalog rather than derived at runtime by applying opacity to another color. Each resource SHALL define both a default and a dark appearance, and each heatmap resource SHALL also carry an increased-contrast variant of both. Color resource additions SHALL land together with the code that references them, because a missing named color resolves silently to a system default rather than failing.

#### Scenario: Every named color resolves to its resource

- **WHEN** the named colors that the code reads are resolved in light, dark, and both increased-contrast appearances
- **THEN** none of them equals the color that a missing resource falls back to

#### Scenario: Every heatmap resource covers all required variants

- **WHEN** the asset catalog is inspected for a heatmap depth level
- **THEN** its background and its numeral each define default and dark appearances plus an increased-contrast variant of both

### Requirement: Avatars use one neutral background next to the full customer name

A customer avatar SHALL be drawn with the LeoKit avatar, whose neutral background is the same for every customer. The app SHALL NOT generate an avatar color from the customer name, because generated colors produce text and background pairs that no contrast assertion covers. The initials SHALL reach at least 4.5:1 against that background in every appearance. The full customer name SHALL be shown next to the avatar, so that customers are not told apart by the avatar alone.

#### Scenario: Initials are legible in every appearance

- **WHEN** an avatar is drawn in light, dark, or either increased-contrast appearance
- **THEN** its initials reach at least 4.5:1 against its background

#### Scenario: Avatars on a screen that has adopted LeoKit

- **WHEN** the customers screen shows customers with different names
- **THEN** every avatar has the same neutral background, and the full name of the customer is next to it
