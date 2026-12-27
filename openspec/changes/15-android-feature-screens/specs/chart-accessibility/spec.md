## MODIFIED Requirements

### Requirement: Donut segments carry category identity through the chart framework

On a platform that draws the donut chart with a charting framework, which is Swift Charts on iOS, donut chart segments SHALL be styled by a category dimension derived from the segment name rather than by directly supplying a raw color, so that the charting framework receives the category identity and can surface it to assistive technology. On a platform where the app draws the chart itself, such as Android, each segment SHALL expose its name and its value to assistive technology. The existing visual palette SHALL be preserved by mapping categories to the current colors through a style scale.

#### Scenario: Segment names reach the accessibility tree

- **WHEN** the donut chart renders segments whose names are already present in its data model
- **THEN** those names are available to assistive technology without requiring a separate visible legend

#### Scenario: Existing colors are unchanged

- **WHEN** the donut chart renders after this change
- **THEN** each category keeps the same color it had before the change

### Requirement: Charts expose a native chart description for structured navigation

Assistive technology SHALL be able to read a chart as a whole and then point by point: the chart SHALL have a summary, and every data point SHALL be reachable with its name and its value, in the plotted order. On a platform that has a native chart description, which is `AXChartDescriptor` on iOS, every chart SHALL provide it in addition to its per-point announcements and its summary, so that assistive technology can navigate it as a chart rather than as a list of labelled elements. The native description SHALL name the axes and the data series and SHALL expose the values in their plotted order. On a platform without one, such as Android, the summary and the elements of the data points SHALL carry this information.

Per-point labels answer "what is this element"; the chart description answers "what shape is this data", which is what a chart exists to convey.

#### Scenario: A chart is navigable as a chart

- **GIVEN** a platform with a native chart description
- **WHEN** assistive technology focuses a chart
- **THEN** the platform's chart navigation is available, exposing the axes, the series, and the values in plotted order

#### Scenario: Existing announcements are unchanged

- **WHEN** a chart provides its native description
- **THEN** its per-point labels and its overall summary remain as they were

#### Scenario: Every chart component is covered

- **WHEN** the chart components of a platform with a native chart description are inspected
- **THEN** each provides a native chart description

#### Scenario: A chart on a platform without a native chart description

- **GIVEN** a bar chart with the values of three days on Android
- **WHEN** TalkBack moves through the chart
- **THEN** it reads the summary of the chart and then the name and the value of each of the three days, in the plotted order
