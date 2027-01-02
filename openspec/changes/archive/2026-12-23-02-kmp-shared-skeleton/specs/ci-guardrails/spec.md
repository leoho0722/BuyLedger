## ADDED Requirements

### Requirement: Shared module checks run in continuous integration

Continuous integration SHALL run the Android host unit tests of every shared Gradle module on every push to `main`, on every push to `features/kmp-3.0.0` while that branch exists, and on every pull request, and SHALL run the iOS simulator tests of the shared modules on every such push or pull request that changes files under `shared/`. A failure of the Android host tests SHALL NOT prevent the iOS simulator tests from running. Every job that builds the iOS app SHALL install the same pinned JDK major version that `shared/README.md` names, because the app build runs the shared Gradle build. These jobs SHALL NOT require any repository secret.

#### Scenario: A pull request changes shared code

- **WHEN** a pull request into `features/kmp-3.0.0` changes a file under `shared/`
- **THEN** the shared Android host tests and the shared iOS simulator tests both run, and the iOS unit test job builds the app with the pinned JDK

#### Scenario: A pull request changes only iOS code

- **WHEN** a pull request changes files only under `apps/ios/`
- **THEN** the shared Android host tests still run, and the shared iOS simulator tests are skipped

#### Scenario: Running on a fork without secrets

- **WHEN** the workflow runs in a context with no repository secrets
- **THEN** every shared module job completes without reading a secret
