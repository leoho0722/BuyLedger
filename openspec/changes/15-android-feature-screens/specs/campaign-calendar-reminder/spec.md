## MODIFIED Requirements

### Requirement: Reminder work for one campaign runs one at a time across the whole app

The app SHALL process calendar reminder work (creating, rebuilding, or removing the event) and campaign deletion for the same campaign one at a time across all open windows, in the order the requests were made. When a request's turn comes, the app SHALL read the reminder link currently stored for the campaign and SHALL decide from that link whether an event has to be created, rebuilt, or removed. Requests for different campaigns SHALL NOT wait for each other. Asking for calendar permission SHALL happen before a request joins the queue, so that an open permission prompt does not hold back another window. Work that has already joined the queue SHALL finish after the screen that requested it is closed. The store of the campaign form SHALL request the reminder as part of the write that saves the campaign, so that the request is made even when the form is closed while the save is running. The result of a reminder request SHALL be shown once, by the campaign list of the window that made the request. When another notice of the campaign list arrives while one is waiting or shown, the newer notice SHALL replace it. When that window has no campaign list, another window's list SHALL show it, and when there is none the result SHALL be kept until a campaign list exists.

#### Scenario: Two windows save the same campaign with a reminder

- **GIVEN** a campaign without a reminder is open for editing in two windows
- **WHEN** both windows save it with the reminder turned on, one right after the other
- **THEN** the calendar contains exactly one event for that campaign
- **AND** the campaign's stored link points to that event

#### Scenario: Deleting a campaign while its reminder is being created

- **GIVEN** one window has saved a campaign with a reminder and its event is still being created
- **WHEN** another window deletes that campaign
- **THEN** the deletion waits until the event has been created and linked
- **AND** no event for the deleted campaign remains in the calendar

#### Scenario: Different campaigns do not wait for each other

- **GIVEN** creating the event of one campaign has not finished
- **WHEN** a reminder is requested for another campaign
- **THEN** the other campaign's event is created without waiting

#### Scenario: The requesting screen closes while a request is waiting

- **GIVEN** a reminder request is waiting for an earlier request for the same campaign
- **WHEN** the window that made the request is closed
- **THEN** the request still runs when its turn comes

#### Scenario: The result is shown by the window that made the request

- **GIVEN** two windows show their campaign lists
- **WHEN** one window saves a campaign with a reminder and calendar access is denied
- **THEN** the campaign list of that window shows the message once, and the other window shows none

#### Scenario: No campaign list exists when the result arrives

- **GIVEN** a reminder request whose window was closed before the event was created, and no other window is open
- **WHEN** creating the event fails and a campaign list is created afterwards in the same launch
- **THEN** that list shows the message once

#### Scenario: The form closes while the campaign is being saved

- **GIVEN** the user saved a campaign with a reminder and closed the form before the write finished
- **WHEN** the write succeeds
- **THEN** one calendar event exists for the campaign

### Requirement: Calendar access is requested lazily and denial is surfaced

The system SHALL request full calendar access only at the moment a reminder is created (during save reconcile), not at app launch and not when a reminder is removed. When calendar access is denied, the system MUST NOT create the event, MUST NOT record a link, and SHALL surface an explanatory alert rather than failing silently. Removing an event whose identifier no longer exists in the calendar SHALL be treated as a no-op without error when full calendar access is granted.

Without full calendar access the system cannot tell whether the event still exists, so a removal SHALL be treated as failed. When removing the event fails, turning off the reminder or deleting the campaign SHALL still complete, the stored link SHALL be cleared, and one message SHALL say that the event was not removed and can be deleted in the calendar.

The denial path SHALL be entered only when the access request itself reports that access was not granted. Failures that occur after access has been granted — including event save failure, a missing event identifier, and link persistence failure — SHALL NOT be reported through the denial path, because directing a user to change a permission that is already granted cannot resolve the failure.

Access unavailability SHALL be reported in the terms the user can act on. Access restricted by device policy SHALL be distinguished from access declined by the user, because only the latter can be changed in settings. The absence of any writable calendar SHALL have its own message and SHALL NOT be reported as a permission problem, because opening settings cannot resolve it.

#### Scenario: Access denied surfaces an alert

- **WHEN** saving would create a reminder but calendar access is denied
- **THEN** the system creates no event, records no link, and shows an alert explaining that calendar access is required

#### Scenario: Granted access does not route to the denial path

- **WHEN** calendar access has been granted and reminder creation subsequently fails
- **THEN** the denial alert is not shown

#### Scenario: Restricted access is distinguished from declined access

- **WHEN** calendar access is unavailable because device policy restricts it
- **THEN** the message differs from the one shown when the user declined access, and it does not direct the user to change a setting they cannot change

#### Scenario: No writable calendar is not a permission message

- **WHEN** access is granted but no writable calendar exists
- **THEN** the message states that no writable calendar was found rather than describing a permission problem

#### Scenario: Reminder removal without calendar access tells the user

- **GIVEN** a campaign with a stored reminder and an app without full calendar access
- **WHEN** the user turns the reminder off and saves, or deletes the campaign
- **THEN** no permission is requested, the reminder is off or the campaign is deleted, and one message says that the event was not removed and can be deleted in the calendar

#### Scenario: The event is already gone when the reminder is removed

- **GIVEN** a campaign with a stored reminder whose event the user deleted in the calendar, and full calendar access
- **WHEN** the user turns the reminder off and saves
- **THEN** the reminder is off, no failure is reported, and the message that the reminder was removed is shown

## ADDED Requirements

### Requirement: Completed reminder changes are confirmed briefly

When a request that saving a campaign form made has added, updated or removed the reminder completely, the app SHALL confirm it with a short message that disappears by itself after about four seconds and that the user does not have to dismiss: the reminder was added to the calendar, was updated in the calendar, or was removed from the calendar. The app SHALL NOT show this message when the save did not change the reminder, when any part of the work failed, or when the campaign was deleted. The message SHALL follow the same rules for the window that shows it as the notices, SHALL NOT replace a notice or be replaced by one, and SHALL be visible on the campaign list and on the campaign detail. While the campaign form, a confirmation or a notice of the campaign list or detail is shown, the message SHALL wait until it is closed. A newer message SHALL replace an older one. The message SHALL be announced to screen readers and SHALL NOT block the controls of the screen. A message that has not been shown completely SHALL be shown again after it was covered or the screen was left, except that the app SHALL withdraw it in every window when its campaign is deleted or when a later reminder request for the same campaign changed the reminder or failed, because it is no longer true. While the campaign detail is writing the campaign, the message SHALL wait as it does for a confirmation.

#### Scenario: Each completed reminder change is confirmed

- **GIVEN** full calendar access and an open campaign form
- **WHEN** the user saves the form after turning the reminder on, changing its time, or turning it off
- **THEN** after the form is closed, a short message states that the reminder was added to the calendar, updated in the calendar, or removed from the calendar, and it disappears without an action of the user

#### Scenario: Saving without changing the reminder

- **GIVEN** a campaign with a stored reminder
- **WHEN** the user changes only the note and saves
- **THEN** no message about the reminder is shown

#### Scenario: The confirmation is shown by the window that made the request

- **GIVEN** two windows that both show the campaign list
- **WHEN** the user saves a campaign with a reminder in one window
- **THEN** only that window shows the message that the reminder was added

#### Scenario: The confirmation waits for the form and the dialogs

- **GIVEN** a reminder was added while the campaign form, a confirmation or a notice is shown
- **WHEN** the user closes it
- **THEN** the message that the reminder was added appears after it is closed and not before

#### Scenario: A confirmation that is no longer true is withdrawn

- **GIVEN** the message that a reminder was added is waiting or has not been shown completely
- **WHEN** the user deletes that campaign from the list, from its detail or in another window
- **THEN** the message does not appear again
