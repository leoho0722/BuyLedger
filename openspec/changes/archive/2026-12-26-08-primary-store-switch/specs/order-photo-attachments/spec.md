## MODIFIED Requirements

### Requirement: Order collection reads exclude photo bytes

The read path that returns all orders SHALL return each order with an empty photo list and SHALL NOT read photo bytes, whichever store is primary: with the SwiftData store it SHALL declare the attributes it fetches so that the photo attribute is excluded, and with the shared database it SHALL NOT open any photo file. Photo bytes SHALL be obtainable only through a separate read addressed by order identifier. Consequently an empty photo list on an order obtained from a collection read SHALL NOT be interpreted as the order having no photos. The read that rewrites order fee entries when a fee item is renamed SHALL likewise read no photo bytes, declaring the same fetched-attribute list as the collection read when it reads the SwiftData store.

#### Scenario: Collection read carries no photo bytes

- **WHEN** all orders are read and one of them has stored photos
- **THEN** that order is returned with an empty photo list

#### Scenario: Collection read from the shared database opens no photo file

- **GIVEN** the shared database is the primary store and the two photo files of an order were deleted from the disk
- **WHEN** all orders are read
- **THEN** the read succeeds and the order is returned with an empty photo list

#### Scenario: Photos are retrievable by order identifier

- **WHEN** the photos of a stored order are requested by its identifier
- **THEN** the stored photos are returned in their persisted order

#### Scenario: Requesting photos for an unknown order is not an error

- **WHEN** photos are requested for an identifier that matches no stored order
- **THEN** an empty list is returned rather than an error being raised

#### Scenario: Rewriting orders for a renamed fee item reads no photo bytes

- **WHEN** a fee item is renamed and all orders are read from the SwiftData store to find and rewrite those whose fee entries use it
- **THEN** that read declares the same fetched-attribute list as the collection read, which lists every order attribute except the photo attribute
