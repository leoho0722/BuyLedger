## MODIFIED Requirements

### Requirement: Order collection reads exclude photo bytes

The read path that returns all orders SHALL return each order with an empty photo list and SHALL declare the attributes it fetches so that the photo attribute is excluded. Photo bytes SHALL be obtainable only through a separate read addressed by order identifier. Consequently an empty photo list on an order obtained from a collection read SHALL NOT be interpreted as the order having no photos. The read that rewrites order fee entries when a fee item is renamed SHALL likewise exclude the photo attribute by declaring the same fetched-attribute list as the collection read.

#### Scenario: Collection read carries no photo bytes

- **WHEN** all orders are read and one of them has stored photos
- **THEN** that order is returned with an empty photo list

#### Scenario: Photos are retrievable by order identifier

- **WHEN** the photos of a stored order are requested by its identifier
- **THEN** the stored photos are returned in their persisted order

#### Scenario: Requesting photos for an unknown order is not an error

- **WHEN** photos are requested for an identifier that matches no stored order
- **THEN** an empty list is returned rather than an error being raised

#### Scenario: Rewriting orders for a renamed fee item reads no photo bytes

- **WHEN** a fee item is renamed and all orders are read to find and rewrite those whose fee entries use it
- **THEN** that read declares the same fetched-attribute list as the collection read, which lists every order attribute except the photo attribute

## REMOVED Requirements

### Requirement: Order photo bytes live outside the order row

**Reason**: Its main sentence requires photo payloads to be stored adjacent to the order record rather than inline in it, but external storage was measured not to take effect for the stored photo array, so photos have always been stored inline in the order row and the state it describes does not exist. Its fallback clause required read paths to exclude the photo attribute explicitly, but among the app's runtime reads only the collection read and the read that rewrites orders when a fee item is renamed do so; both are now stated in "Order collection reads exclude photo bytes", and the other reads of order records are not constrained by this change. Both of its scenarios are superseded by the scenarios of "Order collection reads exclude photo bytes".

**Migration**: The collection read and the fee-item rename rewrite follow "Order collection reads exclude photo bytes": they declare the shared fetched-attribute list that excludes the photo attribute, and photos are read separately by order identifier. Excluding the photo attribute from any other read of order records requires a separate change.
