## MODIFIED Requirements

### Requirement: Total data-layer failure is surfaced at launch rather than silently absorbed

While the ledger cannot be used, the app SHALL NOT present an apparently working interface backed by volatile storage or by an empty ledger. It SHALL block the interface with the screen defined by `persistence-failure-recovery` on iOS and by `android-app` on Android, which states the reason and, when files of the ledger exist, that they stay on the device. A launch failure is distinct from a per-screen load failure, which retains its retry affordance.

#### Scenario: Volatile fallback is never presented as normal operation

- **WHEN** the shared database cannot be opened
- **THEN** the app presents the blocking failure state instead of the normal interface, so that no user input is accepted into storage that will be discarded at next launch

#### Scenario: Launch failure is distinguished from screen load failure

- **WHEN** a screen's data query fails while the ledger itself opened successfully
- **THEN** the screen shows its own failure state with a retry control and the app remains usable

##### Example: failure scope resolution

| Ledger opened            | Screen query succeeded | Resulting presentation |
| ------------------------ | ---------------------- | ---------------------- |
| no | not reached | blocking launch failure screen, no navigation |
| yes | no | per-screen failure state with retry control |
| yes | yes | normal content |

#### Scenario: Recovery instruction is actionable

- **WHEN** the blocking failure state is presented
- **THEN** it offers a retry or a confirmed recovery action and states what the user must do next, rather than only reporting that something went wrong
