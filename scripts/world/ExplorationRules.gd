class_name ExplorationRules
extends Resource

## Free exploration is the default for the whole map, including the final encounter.
## These queries may run repeatedly. Keep run-specific data in WorldState.
## Discovery and movement never depend on either decision.

func allows_entry(_point: EncounterPoint) -> bool:
	return true

func allows_rewards(_point: EncounterPoint) -> bool:
	return true
