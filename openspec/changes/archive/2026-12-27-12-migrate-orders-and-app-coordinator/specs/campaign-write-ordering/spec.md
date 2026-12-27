## MODIFIED Requirements

### Requirement: Campaign write failures are visible to the user

A failed campaign write SHALL be presented to the user with the reason. A failed save from the add/edit form SHALL be shown inside the form: the form SHALL stay open until the write finishes, and a failure SHALL keep it open with the entered content so that the user can save again or leave it. Every other failed campaign write SHALL be presented as a dismissible dialog. A failure message SHALL NOT be written to state that no presentation reads, because that leaves the code appearing to handle errors while the user observes nothing. Load failures SHALL keep their existing persistent presentation and SHALL NOT share a carrier with one-shot operation failures.

While the add/edit form is open, or is closing by any path (a completed save, canceling, confirming discard, or swiping down), a failure dialog SHALL NOT replace or interrupt the form; it SHALL be held and presented once the form has finished closing, because a dialog set during the sheet's dismissal is discarded by the system while the state still claims it is shown. When several failures arrive in that window, the most recent one SHALL be presented.

#### Scenario: Silent failure is not possible

- **WHEN** any campaign write fails
- **THEN** the reason is presented to the user, inside the form for a save from the add/edit form and in a dialog for every other write

#### Scenario: Dismissal leaves no residue

- **WHEN** the user dismisses a campaign write failure dialog
- **THEN** no error text remains in the campaign presentation

#### Scenario: No unread failure carrier remains

- **WHEN** the states of the campaign list, the campaign detail and the add/edit form are inspected
- **THEN** none of them holds a failure message that no presentation reads

#### Scenario: A failed save keeps the form open

- **WHEN** the user saves the add/edit form and the campaign write fails
- **THEN** the form stays open with the entered content and shows the reason, and the user can save again or leave the form

##### Example: failing save of a new campaign

- **GIVEN** campaign writes are made to fail and the add form contains the name "失敗開團"
- **WHEN** the user taps save
- **THEN** the form stays open with the name "失敗開團" and shows "開團儲存失敗，請稍後再試。", and the campaign list does not contain "失敗開團"

#### Scenario: A failure arriving while the form is open waits for it to close

- **WHEN** a campaign write failure arrives while the add/edit form is still open, and the user later cancels the form
- **THEN** the form stays open until the user cancels, and the failure dialog is presented only after the form has finished closing

##### Example: automatic status update fails while the add form is open

- **GIVEN** the add form is open and the automatic close-date status update of an existing campaign fails
- **WHEN** the user later taps cancel on the unchanged form
- **THEN** the form remains open until that tap, and only after it finishes closing a dialog with the message "開團狀態自動更新失敗，請稍後再試。" is shown
