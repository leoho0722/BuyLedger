## MODIFIED Requirements

### Requirement: Dependency graphs are verified before they run

Every shared dependency module SHALL be checked with Koin's `verify()` in an Android host test, and every iOS-only module SHALL be exercised by an iOS simulator test that calls `initKoin` and then calls every exported accessor function. The platform module of Android SHALL be created only by `:bridge` from a typed set of platform bindings in which every capability is a required value, and an Android host test SHALL start the production modules and create every store once. A missing binding SHALL fail to compile or fail one of these tests rather than crash the app at run time.

#### Scenario: A binding is removed

- **WHEN** the registration of the `Clock` binding is removed from `coreModule`
- **THEN** the Android host test that calls `verify()` fails

#### Scenario: Calling every accessor on iOS

- **WHEN** the iOS simulator test initialises the container and calls each exported accessor
- **THEN** every call returns an object and the test passes

#### Scenario: Creating every store on Android

- **GIVEN** the production Android modules with platform bindings that are test doubles
- **WHEN** the Android host test creates every store
- **THEN** every store is created, and removing a registration that a store needs makes the test fail
