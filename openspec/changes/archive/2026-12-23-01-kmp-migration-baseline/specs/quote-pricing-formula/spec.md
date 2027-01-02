## ADDED Requirements

### Requirement: Quote amounts are converted by one division

The quote SHALL convert a foreign amount to TWD by dividing the amount by the number of foreign units that one TWD buys, or, when the exchange rate snapshot is based on the source currency, by multiplying the amount by the TWD rate in the snapshot. It SHALL NOT multiply the amount by a quotient that was computed from the rate beforehand, because that quotient is truncated. The foreign card payment amount of a quote SHALL be the item price plus the foreign domestic shipping in the source currency, converted once after the addition, and every fee based on the foreign card payment amount SHALL use it. In a quote, an amount without a usable exchange rate SHALL convert to 0. The exchange rate screen SHALL convert the entered amount with the same calculation as the quote, so that both screens give the same TWD amount for the same rate. The rates of a snapshot SHALL equal the decimal numbers written in the response of the exchange rate service, without passing through a binary floating-point number.

#### Scenario: A foreign amount that converts to a whole number

- **GIVEN** an exchange rate of 4.75 JPY per TWD and a 1 percent fee on the foreign card payment amount that rounds down
- **WHEN** the user enters an item price of 475 JPY
- **THEN** the item price converts to exactly 100 TWD and the fee is 1 TWD

#### Scenario: Item price and shipping that add up to a whole number

- **GIVEN** an exchange rate of 4.75 JPY per TWD and a 1 percent fee on the foreign card payment amount that rounds down
- **WHEN** the user enters an item price of 474 JPY and a foreign domestic shipping of 1 JPY
- **THEN** the fee is 1 TWD, although neither amount converts to a terminating decimal on its own

#### Scenario: A conversion that does not terminate with a whole fee

- **GIVEN** an exchange rate of 4.7124 JPY per TWD and a 1.5 percent fee on the foreign card payment amount that rounds down
- **WHEN** the user enters an item price of 15,708 JPY
- **THEN** the fee is 50 TWD, although the item price converts to 3333.33… TWD

#### Scenario: A rate received from the exchange rate service

- **GIVEN** the exchange rate service responds with the base currency TWD and a JPY rate of 4.7123
- **WHEN** the user enters an item price of 47,123 JPY
- **THEN** the item price converts to exactly 10,000 TWD

#### Scenario: The exchange rate screen converts like the quote

- **GIVEN** an exchange rate of 4.4 JPY per TWD
- **WHEN** the user enters 33 JPY on the exchange rate screen
- **THEN** the converted amount is exactly 7.5 TWD

#### Scenario: A snapshot based on the source currency

- **GIVEN** an exchange rate snapshot based on USD with a TWD rate of 32.45
- **WHEN** the user enters an item price of 19.99 USD
- **THEN** the item price converts to 648.6755 TWD
