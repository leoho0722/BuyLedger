## ADDED Requirements

### Requirement: Reminder work for one campaign runs one at a time across the whole app

The app SHALL process calendar reminder work (creating, rebuilding, or removing the event) and campaign deletion for the same campaign one at a time across all open windows, in the order the requests were made. When a request's turn comes, the app SHALL read the reminder link currently stored for the campaign and SHALL decide from that link whether an event has to be created, rebuilt, or removed. Requests for different campaigns SHALL NOT wait for each other. Asking for calendar permission SHALL happen before a request joins the queue, so that an open permission prompt does not hold back another window. Work that has already joined the queue SHALL finish after the screen that requested it is closed.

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
