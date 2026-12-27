## MODIFIED Requirements

### Requirement: Automatic transition from ongoing to closed at the close date

The system SHALL automatically transition a campaign from ongoing to closed once the close date's day has passed. The comparison SHALL be made at day granularity using an injected calendar: a campaign whose close date falls on the current day SHALL remain ongoing, and SHALL transition only from the following day onward. Timestamp-level comparison SHALL NOT be used, because the close date is chosen as a date while the stored value carries the time of creation, which would close a campaign within minutes of being created with today's date.

The evaluation SHALL run when the campaigns are read successfully for the first time after a launch, and when the app returns to the foreground or the platform reports a significant time change on a local day that differs from the day of the last evaluation, using an injected current date rather than reading the system clock directly. It SHALL NOT run when the campaigns are read again after a change, or when the app returns to the foreground on the same day, so that saving or leaving the app does not undo a status that the user has just set back to ongoing. A campaign without a close date SHALL remain ongoing until changed manually. The transition SHALL apply only to campaigns whose status is ongoing.

A campaign that was already transitioned to closed under the previous timestamp-level comparison SHALL NOT automatically revert to ongoing under this day-granularity comparison, because the transition only evaluates campaigns whose status is currently ongoing. Reopening such a campaign requires a manual status change. That is a known limitation, not a closed risk.

#### Scenario: Close date today stays ongoing

- **WHEN** the system evaluates an ongoing campaign whose close date falls on the current day
- **THEN** the campaign status remains ongoing

#### Scenario: Past close date transitions to closed

- **WHEN** the system evaluates an ongoing campaign whose close date fell on an earlier day
- **THEN** the campaign status becomes closed and the change is persisted

#### Scenario: Missing close date stays ongoing

- **WHEN** the system evaluates an ongoing campaign that has no close date
- **THEN** the campaign status remains ongoing

#### Scenario: A close date passes while the app stays open

- **GIVEN** an ongoing campaign whose close date is today, and an app that stays in memory overnight
- **WHEN** the app returns to the foreground on the next day
- **THEN** the campaign status becomes closed and the change is persisted

#### Scenario: Setting an overdue campaign back to ongoing

- **GIVEN** a campaign whose close date has passed and that was closed automatically
- **WHEN** the user sets it back to ongoing, and the app then goes to the background and returns on the same day
- **THEN** the campaign is still ongoing

#### Scenario: Previously mis-closed campaign does not auto-revert

- **WHEN** a campaign was already transitioned to closed under the previous timestamp-level comparison, even though its close date falls on the current day under this day-granularity rule
- **THEN** the campaign status remains closed until the user manually changes it

##### Example: transition evaluation at day granularity

| Status before | Close date relative to current day | Status after |
| ------------- | ---------------------------------- | ------------ |
| ongoing       | an earlier day                     | closed       |
| ongoing       | the current day, earlier time      | ongoing      |
| ongoing       | the current day, later time        | ongoing      |
| ongoing       | a later day                        | ongoing      |
| ongoing       | none                               | ongoing      |
| closed        | an earlier day                     | closed       |

### Requirement: Campaign list shows progress derived from member orders

The system SHALL show, for each campaign, its status, order count, total charged amount, received amount, and delivery progress, all derived from its member orders. When there are no campaigns, the system SHALL show an empty state and SHALL NOT render placeholder data.

When the campaigns can be read but the orders cannot, the list and the campaign detail SHALL still show the campaigns and SHALL state that the orders could not be loaded together with a control that retries the load. The list MAY omit this statement while the status filter leaves no campaign to show. The automatic transition at the close date SHALL still be evaluated, because it does not depend on the orders.

Figures derived from orders SHALL come from the last successful read of the orders, together with the campaigns read at the same time, so that renaming a campaign after that read does not change its figures. A campaign that has no such figures, because the orders were never read or the campaign was added after that read, SHALL be shown without figures. When the campaigns themselves cannot be read after they were read before, the campaigns and figures already shown SHALL remain, orders read at that time SHALL NOT be combined with them, and the same statement with the retry control SHALL be shown.

#### Scenario: List row shows derived progress

- **WHEN** the campaign list is displayed and a campaign has member orders
- **THEN** that campaign row shows its status, order count, total charged amount, received amount, and delivery progress

#### Scenario: No campaigns shows an empty state

- **WHEN** there are no campaigns
- **THEN** the campaign list shows an empty state

#### Scenario: Orders cannot be read

- **GIVEN** the campaigns are read successfully and the first read of the orders fails
- **WHEN** the campaign list or a campaign detail is displayed
- **THEN** the campaigns are shown without order counts, amounts or progress, and a message with a retry control states that the orders could not be loaded

#### Scenario: Orders can be read again

- **GIVEN** the campaign list shows campaigns without figures because the orders could not be read
- **WHEN** the user retries and the orders are read successfully
- **THEN** every campaign row shows its order count, amounts and progress, and the message is removed

#### Scenario: Orders fail after they were read

- **GIVEN** the campaign list and a campaign detail show figures from orders that were read successfully
- **WHEN** the campaign is renamed and the following read of the orders fails
- **THEN** the new campaign name is shown with the same figures as before, together with a message and a retry control stating that the orders could not be loaded

#### Scenario: Campaigns fail after they were read

- **GIVEN** the campaign list and a campaign detail show campaigns and figures that were read successfully
- **WHEN** an order is changed and the following read of the campaigns fails
- **THEN** the campaigns and figures shown before remain, together with the same message and retry control
- **AND** retrying shows the changed order once the campaigns are read again
