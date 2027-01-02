## ADDED Requirements

### Requirement: Backend checks run in continuous integration

Continuous integration SHALL check the backend service on every push to `main`, on every push to `features/kmp-3.0.0` while that branch exists, and on every pull request, when files other than Markdown under `apps/backend/`, `shared/backend-contract/` or `.github/` changed or the base commit cannot be resolved, and on every manual dispatch. The backend job SHALL use the same change detection as the test jobs of the other platforms. The checks SHALL cover the Go source format, `go vet`, all Go tests with the race detector, and a build of every command for Linux on arm64, which is the platform the service runs on. The Go version SHALL be read from `apps/backend/go.mod`. The checks SHALL NOT read any repository secret and SHALL NOT contact a cloud account, Firebase, or an API provider.

#### Scenario: A backend test fails

- **WHEN** a pull request changes a file under `apps/backend/` and a Go test fails
- **THEN** the backend job fails and names the test

#### Scenario: A contract sample changes

- **WHEN** a pull request changes only a file under `shared/backend-contract/`
- **THEN** the backend job runs and fails if the output of the handlers no longer matches the sample

#### Scenario: A pull request changes only iOS code

- **WHEN** a pull request changes files only under `apps/ios/`
- **THEN** the backend job is skipped

#### Scenario: A pull request changes only backend documents

- **WHEN** a pull request changes only `apps/backend/README.md` and `shared/backend-contract/README.md`
- **THEN** the backend job and the test jobs of the other platforms are skipped

#### Scenario: Running on a fork without secrets

- **WHEN** the workflow runs in a context with no repository secrets
- **THEN** the backend job completes without reading a secret
