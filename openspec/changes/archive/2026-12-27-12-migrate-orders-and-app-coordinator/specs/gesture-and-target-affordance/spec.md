## MODIFIED Requirements

### Requirement: Filter chips meet the minimum hit region through a shared component

The status and date filter chips of the orders list SHALL use the LeoKit chip, and the unified filter, category and payment method triggers SHALL share one label component and the full-width LeoKit button style. Each of them SHALL provide a hit region of at least 44 by 44 points, and the hit regions of adjacent chips SHALL NOT overlap.

#### Scenario: Each chip is independently tappable

- **WHEN** two filter chips are rendered side by side with the existing spacing
- **THEN** each chip's hit region measures at least 44 points in both dimensions and a tap near the boundary activates the intended chip

##### Example: measured chips before consolidation

| Location | Measured height before | Required |
| -------- | ---------------------- | -------- |
| Compact order list filter chip | about 34 points | at least 44 points |
| Compact order list unified filter trigger | about 34 points | at least 44 points |
| Regular order list status chips | about 32 points | at least 44 points |
| Regular order list date chips | about 32 points | at least 44 points |
| Regular order list category trigger | about 32 points | at least 44 points |
| Regular order list payment method trigger | about 32 points | at least 44 points |






---
