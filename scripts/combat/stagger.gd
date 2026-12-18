extends RefCounted
## Stagger damage: how much poise a blow wears away. When a fighter's poise is spent they are
## knocked back; until then they keep doing what they were doing. Both the hunter and monsters
## use this, so new weapons only need a weight and new armor only needs to add poise.

## Share of stagger damage that gets through once a monster's weapon has glinted.
const COMMITTED := 0.35


## weight: how heavy the weapon is (a hatchet is 9, a mace 30).
## windup: seconds from the start of the attack until it can land; longer hits harder.
## factor: per-attack adjustment, 1 for an ordinary blow.
static func damage(weight: float, windup: float, factor := 1.0) -> float:
	return weight * (0.5 + windup) * factor
