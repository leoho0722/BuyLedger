## MODIFIED Requirements

### Requirement: Overview and insights figures follow a recorded current date

The overview's month figures (revenue, cost, profit, margin, order count, goal progress, the twelve-month profit trend and their month-over-month deltas), the overview's date subtitle, and the insights trend bars, period comparison and order heatmap SHALL be computed against one current date and one ledger calendar. Each computation SHALL read the current date and the calendar once, from the sources that the screen's store received, when it starts, and SHALL record the date and the time zone it used in the same state as its figures. The overview's date subtitle SHALL be formatted from the recorded date and time zone. The overview and insights views SHALL NOT read the current date, the calendar, or the time zone themselves, and only the composition root of the app SHALL read the device's current calendar.

The figures SHALL be recomputed each time the screen's appearance task runs, each time the user retries after a load failure, each time the app returns to the foreground, each time the system reports a significant time change, such as passing midnight while the app stays in the foreground, and each time the orders, the campaigns, the monthly goal, or the selected insights range change. A recomputation SHALL replace the recorded date even when one has already been recorded, and a result computed from older content SHALL NOT replace a newer one. When the calendar settings cannot be used, the computation SHALL keep the calendar of the previous computation, and SHALL show the load failure when there is none.

A load failure SHALL be shown as the failure view with its retry button whether or not figures have been computed before the first content is shown. Until the first computation has finished, each screen SHALL show its loading placeholder. It SHALL NOT show the onboarding, the empty state, or figures before the orders have been read.

The heatmap's weekday labels SHALL be taken from the ledger calendar localized to the app language, ordered from Monday to Sunday.

#### Scenario: Overview month figures follow the recorded date

- **WHEN** the overview computes its figures
- **THEN** its month figures count only the orders inside the month of the date it records, and the previous-month comparison uses the month before it

##### Example: one order in each month

- **GIVEN** a current date of 2026-05-12 10:00 in a calendar fixed to UTC, and two revenue-attributed orders: one on 2026-05-03 with revenue 1000, one on 2026-04-20 with revenue 800
- **WHEN** the overview computes its figures
- **THEN** this month's revenue is 1000, this month's order count is 1, and the revenue delta is the Decimal 0.25

#### Scenario: Figures follow data changes

- **WHEN** the orders, the campaigns, the monthly goal, or the insights range change while figures are shown
- **THEN** the figures are recomputed from the new content against the current date, without waiting for the screen to appear again, and the previous figures stay on screen until the new ones are ready

##### Example: a new order in the current month

- **GIVEN** a current date of 2026-05-12 10:00 in a calendar fixed to UTC and one revenue-attributed order on 2026-05-03 with revenue 1000
- **WHEN** an order on 2026-05-10 with revenue 500 is added to the overview's orders
- **THEN** this month's revenue is 1500

#### Scenario: Figures move to the new month when the app returns to the foreground

- **WHEN** the overview shows figures, the app moves to the background, the month changes, and the app returns to the foreground
- **THEN** the figures are recomputed against the current date when the app becomes active, without the overview's appearance task running again

##### Example: returning after the month ends

- **GIVEN** figures computed at 2026-05-31 23:50 in a calendar fixed to UTC, and one revenue-attributed order on 2026-05-31 with revenue 1000
- **WHEN** the app goes to the background and returns to the foreground at 2026-06-01 00:30
- **THEN** this month's revenue is 0 and this month's order count is 0, and the 2026-05-31 order counts toward the previous month

#### Scenario: Insights follow a significant time change while on screen

- **WHEN** the insights screen stays on screen in the foreground and the system reports a significant time change
- **THEN** the figures are recomputed against the current date without the insights appearance task running again

##### Example: midnight passes on the thirty-day range

- **GIVEN** the thirty-day range and figures computed at 2026-05-12 23:50 in a calendar fixed to UTC
- **WHEN** the system reports a significant time change at 2026-05-13 00:00
- **THEN** the last trend bar is labelled "05/13" instead of "05/12"

#### Scenario: A retry reads the orders again and uses the date of the retry

- **WHEN** the overview or the insights screen shows a load failure and the user taps retry
- **THEN** the screen returns to its loading placeholder, the orders are read again, and the figures are computed against the date at which the retry's result arrives

##### Example: retrying the next morning

- **GIVEN** the overview showed a load failure at 2026-05-12 10:00 in a calendar fixed to UTC
- **WHEN** the user taps retry at 2026-05-13 09:00 and the orders are read
- **THEN** the recorded date is 2026-05-13 09:00, and the month figures use May 2026

#### Scenario: No figures are shown before the first computation has finished

- **WHEN** the orders have not been read yet, or the first computation has not finished
- **THEN** the screen shows its loading placeholder instead of the onboarding, the empty state, or any figure, while a load failure is shown as the failure view

##### Example: what each screen shows

| Orders read | Orders | First computation | Overview shows | Insights shows |
| ----------- | ------ | ----------------- | -------------- | -------------- |
| failed | none | not started | failure view with retry | failure view with retry |
| not yet | none | not started | loading placeholder | loading placeholder |
| yes | 3 | running | loading placeholder | loading placeholder |
| yes | 0 | not needed | onboarding | empty state |
| yes | 3 | finished | overview figures | analytics |

#### Scenario: Heatmap weekday labels follow the app language

- **WHEN** the insights heatmap renders its weekday labels
- **THEN** the labels come from the ledger calendar localized to the app language, starting on Monday

##### Example: labels per app language

| App language | Weekday labels from Monday to Sunday |
| ------------ | ------------------------------------ |
| Traditional Chinese | 一, 二, 三, 四, 五, 六, 日 |
| English | M, T, W, T, F, S, S |

#### Scenario: Views do not read the current date

- **WHEN** the production sources are scanned
- **THEN** no view reads the current date, the calendar or the time zone from the system, and only the composition root reads the device's current calendar
