## MODIFIED Requirements

### Requirement: Migration work flows through one feature branch and per-phase branches

All work of the Kotlin Multiplatform migration SHALL land on the feature branch `features/kmp-3.0.0`, which is created from `main`. Each migration phase SHALL use one phase branch named `kmp/phase-<n>-<name>`. Each completed change SHALL be merged into the feature branch through its own pull request, opened from the branch on which the change was implemented. The feature branch SHALL be merged into `main` only when 3.0.0 is released. Fixes made on `main` during the migration SHALL be merged into the feature branch before the next pull request of an active phase branch.

The branch on which a change starts SHALL depend on the pull request of the previous change:

- When that pull request has merged, the first change of a phase SHALL create its phase branch from the current tip of the feature branch, and a later change of the phase SHALL continue on the phase branch after merging the feature branch into it.
- When that pull request is still open and its checks have passed, the next change SHALL NOT wait for the merge. It SHALL start on a branch created from the tip of the branch of that pull request: the phase branch of the new phase when the change opens a phase, and a branch named `<phase branch>-<two-digit change number>` otherwise. Its own pull request SHALL also target `features/kmp-3.0.0` and SHALL name the pull request that must merge first. The independent review of its diff SHALL compare against the tip of the branch from which it was created, so that the previous change is not reviewed twice.

A pull request SHALL merge into the feature branch only when merging the current tip of the feature branch into its commit leaves the file tree of that commit unchanged, because its checks have then run on the combined content. When the file tree would change, the branch SHALL first merge the feature branch and its checks SHALL pass again on the new commit. This applies to every pull request of the migration, whether or not it was created from another one.

A phase branch SHALL be deleted after the last change of its phase has merged, and a branch named `<phase branch>-<two-digit change number>` SHALL be deleted after its own pull request has merged.

A precondition that only requires an earlier change to be merged SHALL count as met while the pull request of that change is open, its checks have passed and its archive is part of that pull request. The entry gate of a phase, an installed build, an observation period and a confirmation by the user SHALL still be waited for before the change starts, except for the changes that "Each phase starts only after its entry gate is met" allows to be developed ahead. For those changes these conditions SHALL be waited for before their pull requests merge, and an earlier change whose archive waits for a confirmation on the device SHALL count as met once its pull request is open and its checks have passed.

#### Scenario: A change of a phase is completed

- **WHEN** a migration change passes its acceptance tasks on its phase branch
- **THEN** a pull request from that phase branch into `features/kmp-3.0.0` carries the change, and no pull request from a phase branch targets `main`

#### Scenario: The next change of the same phase starts

- **WHEN** the next change of a phase starts after the previous change of that phase has merged
- **THEN** it continues on the same phase branch, and the phase branch is deleted only after the last change of the phase has merged

##### Example: phase branch names

| Phase | Branch |
| ----- | ------ |
| 0 | kmp/phase-0-baseline |
| 1 | kmp/phase-1-shared-foundation |
| 2 | kmp/phase-2-shadow |
| 3 | kmp/phase-3-primary-switch |
| 4 | kmp/phase-4-shared-presentation |
| 5 | kmp/phase-5-android |
| 6 | kmp/phase-6-finalize |

#### Scenario: The previous pull request is still open

- **GIVEN** the pull request of `kmp/phase-0-baseline` is open and its checks have passed
- **WHEN** the first change of Phase 1 is ready to start
- **THEN** `kmp/phase-1-shared-foundation` is created from the tip of `kmp/phase-0-baseline`, and the later pull request of that change names the open pull request as the one to merge first

#### Scenario: The next change of a phase starts while the previous one is open

- **GIVEN** the pull request of `02-kmp-shared-skeleton` from `kmp/phase-1-shared-foundation` is open, its checks have passed and it contains the archive of the change
- **WHEN** `03-swift-export-interop-spike`, whose first task requires `02-kmp-shared-skeleton` to be merged, is ready to start
- **THEN** it starts on `kmp/phase-1-shared-foundation-03` created from the tip of `kmp/phase-1-shared-foundation`, its diff is reviewed against that tip, and the branch is deleted after its own pull request has merged

#### Scenario: The next phase has an unmet entry gate

- **GIVEN** the pull request of `13-finalize-ios-3-0-0` is open and its checks have passed
- **WHEN** the Android foundation change is ready to start
- **THEN** it waits, because the entry gate of Phase 5 requires that change to be merged

#### Scenario: A change is developed ahead of its gate

- **GIVEN** the pull request of `07-shadow-dual-write` is open and its checks have passed, and the shadow-phase build has not been used for two weeks
- **WHEN** `08-primary-store-switch` is ready to start
- **THEN** it starts on `kmp/phase-3-primary-switch` created from the tip of `kmp/phase-2-shadow`, its implementation, tests and review proceed, and its own pull request does not merge before the gate of Phase 3 holds

#### Scenario: A fix is needed on main during the migration

- **WHEN** a fix is merged into `main` while the migration is in progress
- **THEN** `main` is merged into `features/kmp-3.0.0`, and an active phase branch merges the feature branch before opening its next pull request

### Requirement: Each phase starts only after its entry gate is met

A migration phase SHALL start when the pull request of the change that opens it merges into the feature branch, and that pull request SHALL NOT merge until the entry gate of the phase holds. The change that opens the phase SHALL verify the gate and record the evidence before that merge.

The changes of Phases 3 and 4 MAY be implemented, tested and reviewed on their own branches before the gate of their phase holds. Until it holds, their pull requests SHALL NOT merge into the feature branch, and no build that contains them SHALL be uploaded to TestFlight or installed on a device that holds the user's records. When the use of an installed build finds a problem in an earlier change, the fix SHALL be merged into every branch that was created on top of that change, and the tests that the fix affects SHALL pass again on each of them before its pull request merges. When the fix changes a requirement that the delta spec of a later change also contains, including a parked change, that copy SHALL be updated before the later change merges, because archiving it would restore the earlier text. When the fix produces a new build of the rollback target, a later change SHALL repeat its rollback rehearsal with the tag of that build before it merges.

The changes of every other phase SHALL NOT start their implementation until the gate of their phase holds, and the change that opens such a phase SHALL verify the gate in its first task. The gates are:

- Phase 2 starts after the Phase 1 build has been used without a rollback and the interoperability findings of the Swift Export spike are recorded.
- Phase 3 starts after the shadow-phase build has been used for at least two weeks, at least one complete purchasing cycle (open a campaign, take orders, reconcile) has been recorded on it, and every verification run reported zero mismatches or every mismatch has a recorded cause and fix.
- Phase 4 starts after the Phase 3 build has been used for at least two weeks without a rollback; the Swift Export spike findings cover exceptions, cancellation, `suspend` members implemented in Swift, sink callbacks, `StateFlow` export, the transfer of binary content, and the use from Swift of interfaces and types that another shared module than the bridge declares; the formula reconciliation, which computes the device's own data with both the Swift and the Kotlin formulas, has reported zero mismatches; and the LeoKit release that Phase 4 adopts is published with the dark appearance and Dynamic Type support the plan requires.
- Phase 6 starts after at least two TestFlight builds spanning at least two weeks since the primary-store switch required no rollback; the build that contains the last Phase 4 change has completed one full purchasing cycle (open a campaign, take orders, reconcile) that includes order photos and an order merge, with every daily comparison during that cycle reporting no mismatch, and no minimum number of days applies to that build; and a device backup was made after the last of these builds was installed.
- Phase 5 starts after the Phase 6 change `13-finalize-ios-3-0-0` has merged and been archived, so that the shared interfaces Android binds no longer change while TCA and shared stores coexist; Phase 5 does not gate Phase 6.

A change whose design depends on an interoperability finding SHALL, in its first task, compare that finding with its design and SHALL be updated through an ingest before implementation when they disagree.

#### Scenario: Opening Phase 3 too early

- **WHEN** the implementation of the primary-store switch change is reviewed and its checks have passed, and the shadow-phase build has been used for nine days
- **THEN** the gate is recorded as unmet, the pull request stays open, and no build that contains the change is uploaded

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

### Requirement: Decisions made on the user's behalf are recorded for later review

Implementation, testing and verification of a migration change SHALL proceed without asking the user, except for decisions reserved for the user: financial formulas, the handling of existing user data that would change or remove it, new external services or accounts, actions on the user's devices that cannot be automated, uploading a build to TestFlight or expiring one, and merging a pull request into `main`. Once the required reviews have passed and the affected tests pass, the commits, the push and the pull request of a change SHALL be made without asking the user.

A pull request into `features/kmp-3.0.0` that the agent carrying out the migration opened SHALL be merged by that agent without asking the user once all of the following hold:

- An independent review has covered its complete diff, and every finding accepted as required is fixed. This includes a pull request that only archives a change or merges `main`.
- The commit to merge is the reviewed commit, or adds to it nothing but fixes for the findings of that review, the task list and `decisions.md` of the change, the output of `spectra archive`, the marketing version and build number, and a merge of the feature branch or of the branch of the pull request that merges first. A fix that changes code, a spec or a rule is checked once more by a reviewer who did not write it, limited to the difference that the fix makes. That check ends the review when it finds nothing that must be fixed, and suggestions that remain move to a later change; when a second check of the same pull request still finds something that must be fixed, the user decides how to continue. Any other change, including how a conflict in that merge was resolved, is reviewed before the pull request merges.
- Every check of the commit to merge has completed successfully; only a job that the workflow skips by its own condition may be skipped. A commit for which no check has been reported does not meet this condition.
- Every pull request that its description names as the one to merge first has merged, and merging the current tip of the feature branch into the commit to merge leaves its file tree unchanged, as "Migration work flows through one feature branch and per-phase branches" requires.
- The entry gate of the phase to which the change belongs holds, and so does every installation, observation period and user confirmation that "Migration work flows through one feature branch and per-phase branches" requires before the merge; the evidence is recorded.
- The feature branch accepts merges. It does not while the release steps of a change have frozen it.

It SHALL be merged with a merge commit and only at the commit for which these conditions were checked. The pull request of a change whose behavior a later change of the same phase completes SHALL stay open until the pull request of that later change meets every condition except that the earlier one has merged. Both SHALL then merge in order, so that a fix can still ship from the feature branch in the meantime. Any other pull request SHALL NOT be merged without the user.

Every decision made on the user's behalf during a change SHALL be recorded in `decisions.md` of that change when it is made, with the item, the decision, the reason, the alternatives that were considered together with whether a better approach exists and why it was not taken, and the evidence that the result works. The final report of the change SHALL point to that file.

#### Scenario: Reviewing the decisions of a change

- **WHEN** the user reviews a migration change after its implementation
- **THEN** `decisions.md` of that change lists every decision made on the user's behalf with its reason, the alternatives and the evidence, and no such decision is found only in the conversation

#### Scenario: A decision that changes a financial formula

- **WHEN** an implementation problem can only be solved by changing a financial formula
- **THEN** the work on that formula stops and the user is asked before anything is changed, while independent tasks continue

#### Scenario: A stacked pull request is ready to merge

- **GIVEN** the later of two pull requests into `features/kmp-3.0.0` was created from the tip of the earlier one, and it meets every condition except that the earlier one has merged
- **WHEN** the earlier one has merged and merging the feature branch into the commit of the later one leaves its file tree unchanged
- **THEN** the later one is merged at its reviewed and checked commit with a merge commit, without asking the user

#### Scenario: The feature branch gained content that a pull request does not contain

- **GIVEN** the checks of a pull request have passed, and a fix that its branch does not contain has merged into the feature branch since
- **WHEN** the pull request is about to merge
- **THEN** its branch first merges the feature branch, and it merges only after its checks have passed on that new commit

#### Scenario: No check has been reported yet

- **WHEN** a commit has just been pushed to a pull request and no check has been reported for it
- **THEN** the pull request is not merged

#### Scenario: A change that leaves a behavior incomplete

- **WHEN** the pull request of `06-legacy-store-import` meets the conditions and `07-shadow-dual-write` is not finished
- **THEN** it stays open and `07-shadow-dual-write` continues on a branch created from it, and both merge in order once the later one meets every condition except that the earlier one has merged

#### Scenario: A required fix rewrites a rule

- **GIVEN** a review required a change to a spec, and the fix has been committed
- **WHEN** the pull request meets every other condition
- **THEN** it merges only after a reviewer who did not write the fix has checked the difference that the fix makes

#### Scenario: A pull request into main is ready to merge

- **WHEN** the reviews and the checks of a migration pull request into `main` have passed
- **THEN** it stays open until the user decides to merge it

#### Scenario: A second recheck still finds required fixes

- **GIVEN** the fixes of a review were rechecked twice, and the second recheck found another problem that must be fixed
- **WHEN** the pull request meets every other condition
- **THEN** it is not merged and no third round starts until the user decides how to continue
