## MODIFIED Requirements

### Requirement: Decisions made on the user's behalf are recorded for later review

Implementation, testing and verification of a migration change SHALL proceed without asking the user, except for decisions reserved for the user: financial formulas, the handling of existing user data that would change or remove it, new external services or accounts, actions on the user's devices that cannot be automated, uploading a build to TestFlight or expiring one, and merging a pull request into `main`. Once the required reviews have passed and the affected tests pass, the commits, the push and the pull request of a change SHALL be made without asking the user.

A pull request of the migration into `features/kmp-3.0.0` SHALL be merged without asking the user once its required reviews have passed with every must-fix finding resolved, no check of its latest commit has failed or is still running, and every pull request that its description names as the one to merge first has merged. It SHALL be merged with a merge commit and only at the commit whose checks passed. A pull request that does not meet these conditions SHALL NOT be merged.

Every decision made on the user's behalf during a change SHALL be recorded in `decisions.md` of that change when it is made, with the item, the decision, the reason, the alternatives that were considered together with whether a better approach exists and why it was not taken, and the evidence that the result works. The final report of the change SHALL point to that file.

#### Scenario: Reviewing the decisions of a change

- **WHEN** the user reviews a migration change after its implementation
- **THEN** `decisions.md` of that change lists every decision made on the user's behalf with its reason, the alternatives and the evidence, and no such decision is found only in the conversation

#### Scenario: A decision that changes a financial formula

- **WHEN** an implementation problem can only be solved by changing a financial formula
- **THEN** the work on that formula stops and the user is asked before anything is changed, while independent tasks continue

#### Scenario: A stacked pull request is ready to merge

- **GIVEN** the reviews and the checks of a pull request into `features/kmp-3.0.0` have passed, and its description names an earlier pull request that is still open
- **WHEN** the earlier pull request meets the same conditions
- **THEN** the earlier one is merged first and the later one after it, each with a merge commit at the commit whose checks passed, without asking the user

#### Scenario: A pull request into main is ready to merge

- **WHEN** the reviews and the checks of a migration pull request into `main` have passed
- **THEN** it stays open until the user decides to merge it
