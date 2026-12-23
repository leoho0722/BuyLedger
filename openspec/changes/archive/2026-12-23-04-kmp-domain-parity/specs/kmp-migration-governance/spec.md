## MODIFIED Requirements

### Requirement: Migration work flows through one feature branch and per-phase branches

All work of the Kotlin Multiplatform migration SHALL land on the feature branch `features/kmp-3.0.0`, which is created from `main`. Each migration phase SHALL use one phase branch named `kmp/phase-<n>-<name>`. Each completed change SHALL be merged into the feature branch through its own pull request, opened from the branch on which the change was implemented. The feature branch SHALL be merged into `main` only when 3.0.0 is released. Fixes made on `main` during the migration SHALL be merged into the feature branch before the next pull request of an active phase branch.

The branch on which a change starts SHALL depend on the pull request of the previous change:

- When that pull request has merged, the first change of a phase SHALL create its phase branch from the current tip of the feature branch, and a later change of the phase SHALL continue on the phase branch after merging the feature branch into it.
- When that pull request is still open and its checks have passed, the next change SHALL NOT wait for the merge. It SHALL start on a branch created from the tip of the branch of that pull request: the phase branch of the new phase when the change opens a phase, and a branch named `<phase branch>-<two-digit change number>` otherwise. Its own pull request SHALL also target `features/kmp-3.0.0` and SHALL name the pull request that must merge first. The independent review of its diff SHALL compare against the tip of the branch from which it was created, so that the previous change is not reviewed twice.

A pull request SHALL merge into the feature branch only when merging the current tip of the feature branch into its commit leaves the file tree of that commit unchanged, because its checks have then run on the combined content. When the file tree would change, the branch SHALL first merge the feature branch and its checks SHALL pass again on the new commit. This applies to every pull request of the migration, whether or not it was created from another one.

A phase branch SHALL be deleted after the last change of its phase has merged, and a branch named `<phase branch>-<two-digit change number>` SHALL be deleted after its own pull request has merged.

A precondition that only requires an earlier change to be merged SHALL count as met while the pull request of that change is open, its checks have passed and its archive is part of that pull request. The entry gate of a phase, an installed build, an observation period and a confirmation by the user SHALL still be waited for.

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

#### Scenario: A fix is needed on main during the migration

- **WHEN** a fix is merged into `main` while the migration is in progress
- **THEN** `main` is merged into `features/kmp-3.0.0`, and an active phase branch merges the feature branch before opening its next pull request

### Requirement: Decisions made on the user's behalf are recorded for later review

Implementation, testing and verification of a migration change SHALL proceed without asking the user, except for decisions reserved for the user: financial formulas, the handling of existing user data that would change or remove it, new external services or accounts, actions on the user's devices that cannot be automated, uploading a build to TestFlight or expiring one, and merging a pull request into `main`. Once the required reviews have passed and the affected tests pass, the commits, the push and the pull request of a change SHALL be made without asking the user.

A pull request into `features/kmp-3.0.0` that the agent carrying out the migration opened SHALL be merged by that agent without asking the user once all of the following hold:

- An independent review has covered its complete diff, and every finding accepted as required is fixed. This includes a pull request that only archives a change or merges `main`.
- The commit to merge is the reviewed commit, or adds to it nothing but fixes for the findings of that review, the task list and `decisions.md` of the change, the output of `spectra archive`, the marketing version and build number, and a merge of the feature branch. A fix that changes code, a spec or a rule is checked once more by a reviewer who did not write it, limited to the difference that the fix makes. Any other change, including how a conflict in that merge was resolved, is reviewed before the pull request merges.
- Every check of the commit to merge has completed successfully; only a job that the workflow skips by its own condition may be skipped. A commit for which no check has been reported does not meet this condition.
- Every pull request that its description names as the one to merge first has merged, and merging the current tip of the feature branch into the commit to merge leaves its file tree unchanged, as "Migration work flows through one feature branch and per-phase branches" requires.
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
