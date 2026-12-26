## MODIFIED Requirements

### Requirement: Each phase starts only after its entry gate is met

A migration phase SHALL start when the pull request of the change that opens it merges into the feature branch, and that pull request SHALL NOT merge until the entry gate of the phase holds. The change that opens the phase SHALL verify the gate and record the evidence before that merge.

The changes of Phases 3 and 4 MAY be implemented, tested and reviewed on their own branches before the gate of their phase holds. Until it holds, their pull requests SHALL NOT merge into the feature branch, and no build that contains them SHALL be uploaded to TestFlight or installed on a device that holds the user's records. When the use of an installed build finds a problem in an earlier change, the fix SHALL be merged into every branch that was created on top of that change, and the tests that the fix affects SHALL pass again on each of them before its pull request merges. When the fix changes a requirement that the delta spec of a later change also contains, including a parked change, that copy SHALL be updated before the later change merges, because archiving it would restore the earlier text. When the fix produces a new build of the rollback target, a later change SHALL repeat its rollback rehearsal with the tag of that build before it merges.

The changes of every other phase SHALL NOT start their implementation until the gate of their phase holds, and the change that opens such a phase SHALL verify the gate in its first task. The gates are:

- Phase 2 starts after the Phase 1 build has been used without a rollback and the interoperability findings of the Swift Export spike are recorded.
- Phase 3 starts after the shadow-phase build, on the device that holds the user's records, has completed one full purchasing cycle (open a campaign, take orders, reconcile) that includes adding and replacing an order photo, editing an order, changing the status of an order, merging orders and deleting an order; a comparison that ran after the last of these operations reported that both databases are equal; and every verification run reported zero mismatches or every mismatch has a recorded cause and fix. No minimum number of days applies.
- Phase 4 starts after the Phase 3 build, on the device that holds the user's records, has been used without a rollback and has covered every operation that the gate of Phase 3 lists; a comparison that ran after the last of these operations reported that both databases are equal; every verification run reported zero mismatches or every mismatch has a recorded cause and fix; the Swift Export spike findings cover exceptions, cancellation, `suspend` members implemented in Swift, sink callbacks, `StateFlow` export, the transfer of binary content, and the use from Swift of interfaces and types that another shared module than the bridge declares; the formula reconciliation, which computes the device's own data with both the Swift and the Kotlin formulas, has reported zero mismatches; and the LeoKit release that Phase 4 adopts is published with the dark appearance and Dynamic Type support the plan requires. No minimum number of days applies.
- Phase 6 starts after at least two TestFlight builds spanning at least two weeks since the primary-store switch required no rollback; the build that contains the last Phase 4 change has completed one full purchasing cycle (open a campaign, take orders, reconcile) that includes order photos and an order merge, with every daily comparison during that cycle reporting no mismatch, and no minimum number of days applies to that build; and a device backup was made after the last of these builds was installed.
- Phase 5 starts after the Phase 6 change `13-finalize-ios-3-0-0` has merged and been archived, so that the shared interfaces Android binds no longer change while TCA and shared stores coexist; Phase 5 does not gate Phase 6.

A change whose design depends on an interoperability finding SHALL, in its first task, compare that finding with its design and SHALL be updated through an ingest before implementation when they disagree.

#### Scenario: Opening Phase 3 too early

- **GIVEN** the implementation of the primary-store switch change is reviewed and its checks have passed
- **WHEN** the shadow-phase build has been used for three weeks without a mismatch, and no orders have been merged on it
- **THEN** the gate is recorded as unmet, the pull request stays open, and no build that contains the change is uploaded

#### Scenario: The shadow phase covers every listed operation within a few days

- **GIVEN** the shadow-phase build completed a purchasing cycle with every listed operation in nine days
- **WHEN** the comparison after the last operation reports that both databases are equal and no earlier run reported a mismatch
- **THEN** the gate of Phase 3 is recorded as met with the reported statistics, without waiting for more days

#### Scenario: The primary-store build covers every listed operation within a few days

- **GIVEN** the Phase 3 build completed a purchasing cycle with every listed operation in four days without a rollback, and the other conditions of the Phase 4 gate hold
- **WHEN** the comparison after the last operation reports that both databases are equal and no run on that build reported a mismatch
- **THEN** the gate of Phase 4 is recorded as met with the reported statistics, without waiting for more days

#### Scenario: The shadow phase finds a problem while a later change is in development

- **GIVEN** `08-primary-store-switch` is being developed on a branch created from the branch of `07-shadow-dual-write`
- **WHEN** the shadow-phase build records a mismatch whose cause is a defect in `07-shadow-dual-write`
- **THEN** the fix ships in a new shadow-phase build, it is merged into the branch of `08-primary-store-switch`, and the tests it affects pass on that branch before its pull request merges

#### Scenario: Starting Android before the iOS release change

- **WHEN** the Android foundation change is about to start while `13-finalize-ios-3-0-0` is still open
- **THEN** the first task records the Phase 5 gate as unmet and the change does not proceed

#### Scenario: A finding contradicts a later design

- **WHEN** the Swift Export spike recorded that Swift cannot implement a Kotlin `suspend` member, and a later change's design assumes it can
- **THEN** that change's first task records the disagreement and the change is updated through an ingest before any implementation task starts

### Requirement: Each phase closes in a fixed order

The change that closes a phase with a build SHALL proceed in this order: its pull request carries the implementation together with the version and build number change; the pull request merges into the feature branch; the build is archived from the feature branch and tagged; the user confirms the build on the device that holds the production data; only then is the change archived, on a short-lived branch from the feature branch merged through its own pull request. A fix to a build that has already shipped SHALL be made on a branch named `kmp/phase-<n>-fix-<m>` created from the feature branch, and SHALL increment only the build number.

Consecutive changes of one phase MAY share one build and be confirmed on the device together. The design of each of these changes SHALL name the change whose build they share, which is the last of them, and the shared build SHALL follow these rules:

- The first of their pull requests SHALL merge only when every one of them has met all its merge conditions except the merge of the previous one, so that they merge one after another and the feature branch can produce a fix of the build in use until then. Only the pull request of the last change carries the version and build number change.
- From the first of these merges until the last one, no build SHALL be uploaded from the feature branch. After the first merge, a problem of the build in use is fixed in the shared build, or the device returns to the rollback target.
- The confirmation of the shared build SHALL cover what each of these changes asks to be confirmed on the device, and the result SHALL be recorded for each of them.
- After the confirmation, the changes SHALL be archived in the order in which they merged. One pull request MAY carry these archives.

#### Scenario: The device check of a phase build fails

- **GIVEN** the Phase 2 build has been uploaded and tagged, and the change that closes Phase 2 is not yet archived
- **WHEN** the user reports a problem on the device
- **THEN** the fix is made on `kmp/phase-2-fix-1`, the next build keeps version 2.7.0 with a higher build number, and the change is archived only after the fixed build is confirmed

#### Scenario: Several changes of a phase share one build

- **GIVEN** `09-shared-store-core-and-pilot` to `12-migrate-orders-and-app-coordinator` share the build of the last one, and the pull request of `12-migrate-orders-and-app-coordinator` still waits for a check
- **WHEN** the pull request of `09-shared-store-core-and-pilot` meets every merge condition of its own
- **THEN** it does not merge yet; once the pull requests of all four changes only wait for the previous one, they merge in order, one build is uploaded from the feature branch, and the four changes are archived in order after the user has confirmed that build for each of them
