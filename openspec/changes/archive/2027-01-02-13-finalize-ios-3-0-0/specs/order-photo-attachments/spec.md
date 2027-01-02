## MODIFIED Requirements

### Requirement: Order collection reads exclude photo bytes

The read path that returns all orders SHALL return each order with an empty photo list and SHALL NOT read photo bytes. The read of the shared database SHALL NOT open any photo file. The read of the SwiftData store, which is used only to compare both stores before the switch, SHALL declare the attributes it fetches so that the photo attribute is excluded. Photo bytes SHALL be obtainable only through a separate read addressed by order identifier. Consequently an empty photo list on an order obtained from a collection read SHALL NOT be interpreted as the order having no photos.

#### Scenario: Collection read carries no photo bytes

- **WHEN** all orders are read and one of them has stored photos
- **THEN** that order is returned with an empty photo list

#### Scenario: Collection read from the shared database opens no photo file

- **GIVEN** the two photo files of an order were deleted from the disk
- **WHEN** all orders are read
- **THEN** the read succeeds and the order is returned with an empty photo list

#### Scenario: Photos are retrievable by order identifier

- **WHEN** the photos of a stored order are requested by its identifier
- **THEN** the stored photos are returned in their persisted order

#### Scenario: Requesting photos for an unknown order is not an error

- **WHEN** photos are requested for an identifier that matches no stored order
- **THEN** an empty list is returned rather than an error being raised
