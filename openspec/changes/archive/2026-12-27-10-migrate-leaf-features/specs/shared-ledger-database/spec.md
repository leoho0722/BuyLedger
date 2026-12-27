## MODIFIED Requirements

### Requirement: Readers of a query share one source that reads again after changes

For every ledger query that a shared store observes, the shared module SHALL provide one source. All subscribers of a source SHALL receive the result of the same read, and a subscriber that joins while others are subscribed SHALL receive the latest result immediately, except that a fetch failure from before it joined SHALL NOT be delivered to it: the source SHALL read again instead, and the subscriber SHALL receive that result. The source SHALL read again after the change sequence advanced and when a retry is requested; changes that arrive during a read SHALL lead to one further read. Each result SHALL carry the change sequence from before its read. A read that fails, also with an unexpected exception, SHALL deliver a fetch failure and SHALL NOT end the source. A subscriber that is still handling a result when further reads finish SHALL then receive only the newest of their results, whether it is content or a failure, so that outdated results do not pile up. When the last subscriber leaves, the source SHALL stop reading and SHALL drop its result, so that the next subscriber never receives outdated content.

#### Scenario: Two subscribers

- **GIVEN** two subscribers of the order query
- **WHEN** an order is created
- **THEN** the orders are read once and both subscribers receive the new order

#### Scenario: Several changes during one read

- **GIVEN** a read of the orders in progress
- **WHEN** three orders are created before it returns
- **THEN** one further read runs, and its result contains the three orders

#### Scenario: A read fails unexpectedly

- **GIVEN** a source whose read raises an unexpected exception once
- **WHEN** a subscriber receives the failure and requests a retry
- **THEN** the source reads again and delivers the orders

#### Scenario: Joining after a failed read

- **GIVEN** a source with one subscriber whose latest read failed
- **WHEN** another subscriber joins
- **THEN** the orders are read once more, and the first result of the new subscriber is the result of that read

#### Scenario: Subscribing again later

- **GIVEN** a source whose only subscriber left, after which an order was created
- **WHEN** a new subscriber arrives
- **THEN** its first result contains the new order

#### Scenario: A subscriber that cannot keep up

- **GIVEN** a subscriber that is still handling its first result
- **WHEN** a read delivers the order A1, the following read fails, and the subscriber then continues
- **THEN** it receives only the failure, and a requested retry delivers the current orders
