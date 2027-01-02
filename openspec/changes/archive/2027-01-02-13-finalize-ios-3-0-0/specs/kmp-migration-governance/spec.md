## Purpose

規範 3.0.0 Kotlin Multiplatform 遷移期間的工作流程：分支與 PR 的走法、TestFlight build 的來源與版本、安裝會改變資料流程的 build 前的裝置備份、舊 store 的唯讀盤點，各階段的進場條件，以及開 PR 前的獨立審查與代選決定的紀錄。不涵蓋 SwiftData 遷移鏈本身的規則 (見 `schema-migration-plan`)，也不涵蓋 CI 的檢查內容 (見 `ci-guardrails`)。

## MODIFIED Requirements

### Requirement: Migration work flows through one feature branch and per-phase branches

All work of the Kotlin Multiplatform migration SHALL land on the feature branch `features/kmp-3.0.0`, which is created from `main`, until that branch merges into `main`. Each migration phase SHALL use one phase branch named `kmp/phase-<n>-<name>`. Each completed change SHALL be merged through its own pull request, opened from the branch on which the change was implemented. The changes of Phase 5 are the exception: they SHALL be merged through two pull requests that are divided by what they change. The first one, from a branch named `kmp/phase-5-shared`, contains their changes to the shared modules and to the iOS app together with the build number of the next iOS build, because that build contains them; the second one, from the phase branch, adds the Android app and names the first one as the pull request that must merge first. The iOS build MAY be made as soon as the first one has merged: the rules for changes that share one build or that complete each other's behavior do not apply to these two pull requests. `kmp/phase-5-shared` is treated as a phase branch, so its complete diff is reviewed before its pull request opens and it is deleted after that pull request has merged. Both pull requests SHALL merge before the feature branch merges into `main`; when the second one would delay the submission of iOS 3.0.0, the developer decides whether it targets `main` instead. The feature branch SHALL be merged into `main` with a merge commit only after the release conditions of the iOS 3.0.0 build hold, SHALL be frozen from the tag of the first TestFlight build that contains the Phase 6 change until that merge, and SHALL be deleted after that merge. While it is frozen it SHALL accept only a fix from a branch named `kmp/phase-6-fix-<m>` for a problem found in that build, a change that the developer decides on before the submission, such as the production host name, the version of the build tools or the changes that Phase 5 makes to the shared modules and to the iOS app, and a change that touches no build input of the iOS app, such as the Android app, documentation, specifications, tests, workflow files and the archive of a completed change. The build inputs of the iOS app are the files that the upload script checks, except Markdown files. A merge that changes one of them requires a new build, and the freeze starts again from the tag of that build; any other merge needs no new build. Fixes made on `main` during the migration SHALL be merged into the feature branch before the next pull request of an active phase branch, except during that freeze.

The target branch of a pull request SHALL be `features/kmp-3.0.0` until that branch merges into `main`, and `main` afterwards. The branch on which a change starts SHALL depend on the pull request of the previous change:

- When that pull request has merged, the first change of a phase SHALL create its phase branch from the current tip of the target branch, and a later change of the phase SHALL continue on the phase branch after merging the target branch into it.
- When that pull request is still open and its checks have passed, the next change SHALL NOT wait for the merge. It SHALL start on a branch created from the tip of the branch of that pull request: the phase branch of the new phase when the change opens a phase, and a branch named `<phase branch>-<two-digit change number>` otherwise. Its own pull request SHALL target the same branch as the open one and SHALL name the pull request that must merge first. The independent review of its diff SHALL compare against the tip of the branch from which it was created, so that the previous change is not reviewed twice.

A pull request SHALL merge into the target branch only when merging the current tip of the target branch into its commit leaves the file tree of that commit unchanged, because its checks have then run on the combined content. When the file tree would change, the branch SHALL first merge the target branch and its checks SHALL pass again on the new commit. This applies to every pull request of the migration, whether or not it was created from another one, except the pull requests that merge `features/kmp-3.0.0` or `release/ios-3.0` into `main`: these branches SHALL NOT merge `main`, because their builds would then contain changes that were not verified on TestFlight.

A phase branch SHALL be deleted after the last change of its phase has merged, and a branch named `<phase branch>-<two-digit change number>` SHALL be deleted after its own pull request has merged.

A precondition that only requires an earlier change to be merged SHALL count as met while the pull request of that change is open, its checks have passed and its archive is part of that pull request. The entry gate of a phase, an installed build, an observation period and a confirmation by the user SHALL still be waited for before the change starts, except for the changes that "Each phase starts only after its entry gate is met" allows to be developed ahead. For those changes these conditions SHALL be waited for before their pull requests merge, and an earlier change whose archive waits for a confirmation on the device SHALL count as met once its pull request is open and its checks have passed.

#### Scenario: A change of a phase is completed

- **WHEN** a migration change passes its acceptance tasks on its phase branch before the feature branch merges into `main`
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
- **THEN** it starts on `kmp/phase-5-android`, created from the tip of `kmp/phase-6-finalize`, and its own pull request does not merge before the entry gate of Phase 5 holds

#### Scenario: A change is developed ahead of its gate

- **GIVEN** the pull request of `07-shadow-dual-write` is open and its checks have passed, and the shadow-phase build has not completed a purchasing cycle
- **WHEN** `08-primary-store-switch` is ready to start
- **THEN** it starts on `kmp/phase-3-primary-switch` created from the tip of `kmp/phase-2-shadow`, its implementation, tests and review proceed, and its own pull request does not merge before the gate of Phase 3 holds

#### Scenario: A fix is needed on main during the migration

- **WHEN** a fix is merged into `main` while the migration is in progress and the feature branch is not frozen
- **THEN** `main` is merged into `features/kmp-3.0.0`, and an active phase branch merges the feature branch before opening its next pull request

#### Scenario: The feature branch is frozen before it merges

- **GIVEN** the last TestFlight build of the feature branch has been tagged
- **WHEN** a fix is merged into `main` before the feature branch merges into `main`
- **THEN** the fix is not merged into the feature branch, and the feature branch merges into `main` without a build input of the iOS app that differs from the tagged build

#### Scenario: The developer chooses a domain after the first frozen build

- **GIVEN** the first TestFlight build that contains the Phase 6 change has been tagged with the default host name
- **WHEN** the developer chooses a domain of their own for production
- **THEN** the change that adds the domain merges into the frozen feature branch, a new build that contains the chosen host name is uploaded and tagged, and the freeze starts again from that tag

#### Scenario: The Android app merges after the iOS build was tagged

- **GIVEN** build 430 contains the changes that Phase 5 makes to the shared modules and to the iOS app, and the feature branch is frozen from its tag
- **WHEN** the pull request that adds the Android app meets every merge condition and changes no build input of the iOS app
- **THEN** it merges into the feature branch, no new iOS build is made, and the freeze still counts from the tag of build 430

#### Scenario: Android work continues after the feature branch merged

- **GIVEN** `features/kmp-3.0.0` has merged into `main` and been deleted
- **WHEN** further work on the Android app starts
- **THEN** it is made on a branch of Phase 5 created from `main`, and its pull request targets `main`

### Requirement: Each phase starts only after its entry gate is met

A migration phase SHALL start when the pull request of the change that opens it merges into the feature branch, and that pull request SHALL NOT merge until the entry gate of the phase holds. The change that opens the phase SHALL verify the gate and record the evidence before that merge.

The changes of Phase 3 and of every later phase MAY be implemented, tested and reviewed on their own branches before the gate of their phase holds, and such a branch is created from the tip of the branch of the change it follows. Until the gate holds, their pull requests SHALL NOT merge into the feature branch, and no build that contains them SHALL be uploaded to TestFlight or installed on a device that holds the user's records. When the use of an installed build finds a problem in an earlier change, the fix SHALL be merged into every branch that was created on top of that change, and the tests that the fix affects SHALL pass again on each of them before its pull request merges. When the fix changes a requirement that the delta spec of a later change also contains, including a parked change, that copy SHALL be updated before the later change merges, because archiving it would restore the earlier text. When the fix produces a new build of the rollback target, a later change SHALL repeat its rollback rehearsal with the tag of that build before it merges.

An Android change that is developed ahead SHALL NOT reach an iOS build before the gate of Phase 5 holds. Its records SHALL list every change that it makes to the behaviour of the iOS app, and the iOS tests that these changes affect SHALL pass before its pull request merges. Before that pull request opens, its branch SHALL merge the feature branch that contains the finished Phase 6 change, adopt every change that the merge brings to the shared interfaces, and pass its tests again.

The changes of Phase 2 SHALL NOT start their implementation until the gate of their phase holds, and the change that opens it SHALL verify the gate in its first task. The gates are:

- Phase 2 starts after the Phase 1 build has been used without a rollback and the interoperability findings of the Swift Export spike are recorded.
- Phase 3 starts after the shadow-phase build, on the device that holds the user's records, has completed one full purchasing cycle (open a campaign, take orders, reconcile) that includes adding and replacing an order photo, editing an order, changing the status of an order, merging orders and deleting an order; a comparison that ran after the last of these operations reported that both databases are equal; and every verification run reported zero mismatches or every mismatch has a recorded cause and fix. No minimum number of days applies.
- Phase 4 starts after the Phase 3 build, on the device that holds the user's records, has been used without a rollback and has completed the purchasing cycle that the gate of Phase 3 describes, including every operation it lists; a comparison that ran after the last of these operations reported that both databases are equal; every verification run reported zero mismatches or every mismatch has a recorded cause and fix; the Swift Export spike findings cover exceptions, cancellation, `suspend` members implemented in Swift, sink callbacks, `StateFlow` export, the transfer of binary content, and the use from Swift of interfaces and types that another shared module than the bridge declares; the formula reconciliation, which computes the device's own data with both the Swift and the Kotlin formulas, has reported zero mismatches; and the LeoKit release that Phase 4 adopts is published with the dark appearance and Dynamic Type support the plan requires. No minimum number of days applies.
- Phase 6 starts after the user has carried out, on the device that holds the user's records and on builds that contain the last Phase 4 change, each of these operations at least once without a rollback: opening a campaign, adding an order with a photo, replacing an order photo, changing the status of an order, reconciling an order, merging orders and deleting an order; a comparison that ran after the last of these operations reported that both databases are equal, and no earlier run on such a build reported a mismatch; and the user has confirmed on that device the build that contains `03-ios-backend-credentials`. The operations MAY use test records, and no minimum number of days or builds applies. This gate does not require a full purchasing cycle (open a campaign, take orders, reconcile); instead, the user SHALL complete one before a build is submitted to the App Store, on a build that contains the Phase 6 change and the changes that the gate of Phase 5 adds to iOS 3.0.0. Before the first build that contains the Phase 6 change is installed on that device, a comparison SHALL report that both databases are equal and a device backup SHALL be made after that comparison.
- Phase 5 starts after the pull request of the Phase 6 change `13-finalize-ios-3-0-0` has merged into the feature branch, so that the shared interfaces Android binds contain that change, and after the user has confirmed the first build that contains it on the device that holds the user's records. The changes that Phase 5 makes to the shared modules and to the iOS app SHALL ship in the iOS 3.0.0 build: a new build SHALL be made after they merge, and the full purchasing cycle that precedes the submission to the App Store SHALL be completed on that build or on a later one. When a build that is made after that cycle changes how records are written, how amounts are computed or how the database is opened, the developer decides which part of the cycle is repeated on it before the submission. The rest of Phase 5, including the device confirmation and the store release of the Android app, SHALL NOT delay the submission of iOS 3.0.0.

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

#### Scenario: The operations before the write-back stops are carried out in one day

- **GIVEN** the user has confirmed the build that contains `03-ios-backend-credentials`, and has carried out every operation that the gate lists with test records in one day without a rollback
- **WHEN** the gate of Phase 6 is verified, and the comparison after the last operation reported that both databases are equal
- **THEN** the gate of Phase 6 is recorded as met with the reported statistics, without waiting for a full purchasing cycle
- **AND** the first build that contains the Phase 6 change is installed only after a device backup that was made after a comparison reported that both databases are equal
- **AND** no build is submitted to the App Store until the user has completed a full purchasing cycle on a build that contains the Phase 6 change and the changes that Phase 5 makes to the shared modules and to the iOS app

#### Scenario: The shadow phase finds a problem while a later change is in development

- **GIVEN** `08-primary-store-switch` is being developed on a branch created from the branch of `07-shadow-dual-write`
- **WHEN** the shadow-phase build records a mismatch whose cause is a defect in `07-shadow-dual-write`
- **THEN** the fix ships in a new shadow-phase build, it is merged into the branch of `08-primary-store-switch`, every copy of a requirement that the fix changes is updated in the delta specs of the later changes including the parked ones, and before the pull request of `08-primary-store-switch` merges, the tests that the fix affects pass on its branch and the rollback rehearsal is repeated with the tag of the new build

#### Scenario: Starting Android before the iOS release change

- **GIVEN** `13-finalize-ios-3-0-0` is still open
- **WHEN** the Android foundation change is implemented on its own branch
- **THEN** the Phase 5 gate is recorded as unmet, no pull request of the change merges, and its branch adopts the shared interfaces of the finished `13-finalize-ios-3-0-0` before that pull request opens

#### Scenario: The shared changes of Android merge before the iOS submission

- **GIVEN** `13-finalize-ios-3-0-0` has merged into the feature branch, the user has confirmed build 429 that contains it, and no build has been submitted to the App Store
- **WHEN** the pull request with the changes that Phase 5 makes to the shared modules and to the iOS app meets every other merge condition and the user agrees to the merge
- **THEN** it merges into the feature branch, and build 430 is uploaded and tagged
- **AND** the user completes the full purchasing cycle on build 430 before it is submitted, without waiting for a build of the Android app

#### Scenario: A finding contradicts a later design

- **WHEN** the Swift Export spike recorded that Swift cannot implement a Kotlin `suspend` member, and a later change's design assumes it can
- **THEN** that change's first task records the disagreement and the change is updated through an ingest before any implementation task starts

### Requirement: Distributed builds come only from the feature branch

Until the feature branch merges into `main`, every iOS build uploaded to TestFlight during the migration SHALL be built from a commit on `features/kmp-3.0.0` that already contains the merged pull request of the change it ships, and SHALL NOT be built from a phase branch or from `main`. The only exception, before and after that merge, is the renewal of a rollback target, which is built from a commit that differs from the tagged commit of that build in the build number only (see "Every rollback target build stays installable"). When the feature branch merges into `main`, the branch `release/ios-3.0` SHALL be created from the tag of the last build of the feature branch, and every later iOS build of version 3.0.x, including a build that fixes a rejected submission, SHALL be built only from `release/ios-3.0`; `main` SHALL NOT produce an iOS build until a later change schedules the next iOS version and names the branch it ships from. A fix on `release/ios-3.0` SHALL reach that branch through a pull request, and the branch SHALL be merged back into `main` through a pull request after the fixed build has been released. Every commit SHALL reach the feature branch and the release branch through a pull request, including version changes, archive commits and merges from `main`, so that continuous integration has run on every commit that a build can come from. Each uploaded build SHALL be tagged on that commit as `ios-v<marketing version>-b<build number>`. The tag `ios-v3.0.0` SHALL be created only after App Review has approved the submission, on the commit of the build that is released. The marketing version SHALL identify the phase: 2.6.0 after Phase 1, 2.7.0 after Phase 2, 2.8.0 after Phase 3, and 3.0.0 from Phase 4 onwards including the App Store release. Phase 0 SHALL NOT produce a build of its own; its production changes ship in the Phase 1 build.

#### Scenario: Shipping the build of a phase

- **WHEN** the last change of Phase 2 has merged into the feature branch
- **THEN** the TestFlight build is archived from the feature branch with marketing version 2.7.0, and the commit carries a tag such as `ios-v2.7.0-b430`

#### Scenario: Phase 0 completes

- **WHEN** Phase 0 completes
- **THEN** no TestFlight build is uploaded for it, and its formula rounding changes reach the device in the 2.6.0 build

#### Scenario: A fix merged into main during the migration

- **WHEN** a fix is merged into `main` before the feature branch merges into `main`
- **THEN** no TestFlight build is archived from `main`, and the fix reaches the device only through a build of the feature branch after `main` has been merged into it through a pull request

#### Scenario: App Review rejects the build

- **GIVEN** the build tagged `ios-v3.0.0-b460` was rejected, the rejection requires a code change, and `main` already contains shared changes that merged after `release/ios-3.0` was created
- **WHEN** the fix is prepared
- **THEN** it is merged into `release/ios-3.0`, build 461 is archived from that branch and contains none of those later changes, and `ios-v3.0.0` is not created before that submission is approved

#### Scenario: App Review approves the build

- **WHEN** the submission of the build tagged `ios-v3.0.0-b460` is approved and released
- **THEN** `ios-v3.0.0` is created on the commit that carries `ios-v3.0.0-b460`

### Requirement: The upload script enforces where a build comes from

The iOS upload script SHALL refuse to archive when the current branch is neither `features/kmp-3.0.0` nor `release/ios-3.0` or its `HEAD` is not the tip of that branch on the remote, and SHALL refuse to archive when any tracked build input, including everything under `shared/`, differs from `HEAD`. When it is asked to renew a rollback target, it SHALL accept any branch, SHALL require the tag of the build to renew, and SHALL refuse to archive unless `HEAD` differs from that tag in the build number of the Xcode project only. Before an upload it SHALL fetch the tags of the remote, SHALL stop when they cannot be fetched, and SHALL refuse a build number that is not greater than the highest build number among all build tags. After a successful upload it SHALL print the tag `ios-v<marketing version>-b<build number>` that is to be created on `HEAD`, instead of warning that the commit carries no version tag. The change that schedules the next iOS version SHALL update the accepted branches together with the rule in "Distributed builds come only from the feature branch".

#### Scenario: Uploading from a phase branch

- **WHEN** the upload script runs while `kmp/phase-2-shadow` is checked out
- **THEN** it exits with a non-zero status before archiving and names the expected branches

#### Scenario: Uploading from main after the merge

- **GIVEN** the feature branch has merged into `main`
- **WHEN** the upload script runs while `main` is checked out
- **THEN** it exits with a non-zero status before archiving and names `release/ios-3.0`

#### Scenario: Uncommitted shared code

- **GIVEN** a file under `shared/` has an uncommitted change
- **WHEN** the upload script runs on `features/kmp-3.0.0`
- **THEN** it exits with a non-zero status before archiving and lists the changed path

#### Scenario: Local commits that have not been merged through a pull request

- **GIVEN** the local `release/ios-3.0` has a commit that the remote branch does not have
- **WHEN** the upload script runs on that branch
- **THEN** it exits with a non-zero status before archiving and says that the local branch differs from the remote

#### Scenario: Renewing a rollback target

- **GIVEN** `ios-v2.7.0-b430` is about to expire and a branch from that tag changes only the build number to 441
- **WHEN** the upload script runs on that branch with the renewal of `ios-v2.7.0-b430` requested
- **THEN** it passes the branch check, and after the upload it prints the tag `ios-v2.7.0-b441`

#### Scenario: Renewing with other changes

- **GIVEN** a branch from `ios-v2.7.0-b430` changes the build number and one source file
- **WHEN** the upload script runs on that branch with the renewal of `ios-v2.7.0-b430` requested
- **THEN** it exits with a non-zero status before archiving and lists the changed file

#### Scenario: A build number that a renewal already used

- **GIVEN** the tag `ios-v2.7.0-b441` exists and the Xcode project on `release/ios-3.0` has the build number 441
- **WHEN** the upload script runs on that branch
- **THEN** it exits with a non-zero status before archiving and names 442 as the next build number

### Requirement: Each phase closes in a fixed order

The change that closes a phase with a build SHALL proceed in this order: its pull request carries the implementation together with the version and build number change; the pull request merges into the base branch of the phase; the build is made from the branch that this specification allows for it and tagged; the user confirms the build on a device; only then is the change archived, on a short-lived branch from the base branch merged through its own pull request. An Android build SHALL be confirmed on an emulator instead while the user has no Android phone: the change is archived after that check, and what only a phone can confirm is recorded as not verified in `decisions.md` of the change. An Android build that is checked on an emulator and is not uploaded SHALL be a release build of a reviewed commit, needs no tag, and MAY be made before the feature branch merges into `main`; the change SHALL be archived only after the commit that the checked build was made from is part of the base branch of the phase. The base branch of a phase SHALL be the feature branch until it merges into `main` and `main` afterwards. The Phase 6 change SHALL, after the device confirmation, complete the release checks and open the pull request that merges the feature branch into `main`, and SHALL then be archived on a short-lived branch from the base branch. Merging the feature branch into `main` and the work that follows that merge, which is creating the iOS release branch from the build tag, deleting the feature branch and removing the rules and workflow settings that name it, SHALL NOT be tasks of a change, and no change SHALL wait for them before it is archived; the work SHALL follow directly after the merge. An adjustment that is decided after the work of a change is complete SHALL be made in a new change or a pull request of its own and SHALL NOT keep the finished change open. Uploading an Android build to a Google Play track, submitting a build for review in a public store, the result of that review and the release to the public SHALL NOT be a task of a change, and no change SHALL wait for them before it is archived; the rules for a submission and for a fix after a rejection apply whether or not the change is archived. A build SHALL be submitted for review in a public store or released to the public only after the user has confirmed that same build on a device, including a build that fixes a rejection, and an emulator check does not replace this confirmation for an Android build; the first public release of the Android app SHALL follow the public release of iOS 3.0.0. A fix to a phase build that has already shipped SHALL be made on a branch named `kmp/phase-<n>-fix-<m>` created from the base branch of the phase, and SHALL increment only the build number; a fix to an iOS build after the feature branch merged SHALL follow "Distributed builds come only from the feature branch".

Consecutive changes of one phase MAY share one build and be confirmed on the device together. The design of each of these changes SHALL name the change whose build they share, which is the last of them, and the shared build SHALL follow these rules:

- The first of their pull requests SHALL merge only when every one of them has met all its merge conditions except the merge of the previous one, so that they merge one after another and the base branch of the phase can produce a fix of the build in use until then. Only the pull request of the last change carries the version and build number change.
- From the first of these merges until the last one, no build SHALL be made from the base branch and no other pull request SHALL merge into it. After the first merge, a problem of the build in use is fixed in the shared build, or the device returns to the rollback target.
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

#### Scenario: Archiving the change that ends the feature branch

- **GIVEN** the user has confirmed the last build of the frozen feature branch on the device, the release checks are complete, and the pull request that merges the feature branch into `main` is open
- **WHEN** the Phase 6 change is ready to be archived
- **THEN** it is archived through a pull request of its own into the feature branch without waiting for that merge, no new iOS build is made, and the archive reaches `main` together with the feature branch

#### Scenario: Archiving while the store review is still open

- **GIVEN** the user has confirmed the last build on the device, the release checks are complete, and the first store build has not been submitted or has no review result yet
- **WHEN** the Phase 6 change is ready to be archived
- **THEN** it is archived without waiting for the result, and a later rejection that needs a code change is fixed on the branch that "Distributed builds come only from the feature branch" allows at that time, without reopening the change

#### Scenario: The check of an Android build fails

- **GIVEN** the feature branch has merged into `main` and an Android build made from `main` fails its check, on a phone or on an emulator
- **WHEN** the fix is made
- **THEN** it is made on `kmp/phase-5-fix-1` created from `main`, and the Android change is archived only after the fixed build is confirmed

#### Scenario: No Android phone is available

- **GIVEN** a release build of the Android app has passed its check on an emulator, the commit that it was made from is part of the base branch of the phase, nothing has been uploaded to Google Play, and the user has no Android phone
- **WHEN** the Android change is ready to be archived
- **THEN** it is archived with the items that only a phone can confirm recorded as not verified, and the build is not released to the public until the user has confirmed it on a phone
