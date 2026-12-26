## MODIFIED Requirements

### Requirement: Continuous integration requires no repository secrets

The continuous integration workflow in `.github/workflows/ci.yml` SHALL complete without any repository or environment secret. Configuration files that are excluded from version control SHALL be reconstructed in continuous integration from committed template files whose values are obvious placeholders and contain no real credentials or project identifiers. Template files SHALL be excluded from the application bundle. A workflow that needs a secret, such as the backend deployment, SHALL be a separate workflow that does not run for pull requests.

#### Scenario: Fresh clone builds the test host

- **WHEN** the workflow checks out the repository and copies the committed templates into the expected configuration file names
- **THEN** the test host application launches and the unit test suite runs to completion

#### Scenario: Templates never ship

- **WHEN** the application is built
- **THEN** the produced application bundle does not contain any template configuration file

#### Scenario: Real configuration is never committed

- **WHEN** the working tree is inspected after a build
- **THEN** no ignored real configuration file appears as an untracked or modified change

#### Scenario: The deployment workflow is kept apart

- **WHEN** a pull request is opened
- **THEN** the continuous integration workflow runs without a secret, and the backend deployment workflow does not run

### Requirement: Repository-level checks are enforced by remote automation

The repository SHALL define a continuous integration workflow that runs on pushes to the default branch, on pushes to `features/kmp-3.0.0` while that branch exists, on pull requests, and on manual dispatch. The workflow SHALL enforce iOS unit tests on every such push or pull request that changes files other than Markdown under `apps/ios/`, `shared/` or `.github/`, except the backend deployment workflow `.github/workflows/backend-deploy.yml`, and on every manual dispatch. When the base commit cannot be resolved, the workflow SHALL run the iOS unit tests. When the base commit can be resolved, a push or a pull request that changes only Markdown files SHALL NOT run a test job of any platform, including a platform that is added later, such as a backend service. A later push SHALL NOT cancel the run of an earlier push, because each push is compared only with the commit before it. Enforcement SHALL NOT depend on locally installed git hooks, because a hook can be bypassed per invocation and does not survive a fresh clone.

#### Scenario: Failing unit tests are rejected

- **WHEN** a commit that breaks a unit test is pushed
- **THEN** the iOS unit test job fails and publishes a downloadable test result bundle for diagnosis

#### Scenario: A pull request changes only documents

- **WHEN** a pull request changes only Markdown files, such as `apps/ios/README.md`, `shared/README.md` or a spec, or only files that no test job covers, such as an archived change with its `.openspec.yaml`
- **THEN** every test job is skipped, including the iOS unit tests, the shared iOS simulator tests and the shared Android host tests

#### Scenario: A pull request changes only the deployment of the backend

- **WHEN** a pull request changes only `.github/workflows/backend-deploy.yml` and files under `apps/backend/`
- **THEN** the backend checks run, and the iOS unit tests, the shared iOS simulator tests and the shared Android host tests are skipped

#### Scenario: Restoring the change turns the workflow green

- **WHEN** the offending commit is reverted
- **THEN** the same workflow succeeds without further intervention

### Requirement: Shared module checks run in continuous integration

Continuous integration SHALL run the Android host unit tests of every shared Gradle module and the iOS simulator tests of the shared modules on every push to `main`, on every push to `features/kmp-3.0.0` while that branch exists, and on every pull request, when it changes files other than Markdown under `shared/` or `.github/`, except the backend deployment workflow `.github/workflows/backend-deploy.yml`. Both SHALL run on every manual dispatch and when the base commit cannot be resolved. A failure of the Android host tests SHALL NOT prevent the iOS simulator tests from running. Every job that builds the iOS app SHALL install the same pinned JDK major version that `shared/README.md` names, because the app build runs the shared Gradle build. These jobs SHALL NOT require any repository secret.

#### Scenario: A pull request changes shared code

- **WHEN** a pull request into `features/kmp-3.0.0` changes a file other than Markdown under `shared/`
- **THEN** the shared Android host tests and the shared iOS simulator tests both run, and the iOS unit test job builds the app with the pinned JDK

#### Scenario: A pull request changes only iOS code

- **WHEN** a pull request changes files only under `apps/ios/`, and at least one of them is not Markdown
- **THEN** the iOS unit test job runs, and the shared Android host tests and the shared iOS simulator tests are skipped

#### Scenario: Running on a fork without secrets

- **WHEN** the workflow runs in a context with no repository secrets
- **THEN** every shared module job completes without reading a secret
