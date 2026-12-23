extends Node

## Which faction is controlled by the simple AI. Neutral means no AI.
var ai_faction: Faction.Type = Faction.Type.NEUTRAL
## When true, both main factions are controlled by the AI.
var all_ai: bool = false

func get_ai_factions() -> Array[int]:
	if all_ai:
		return [Faction.Type.DELIAN, Faction.Type.PELOPONNESIAN]
	if ai_faction == Faction.Type.NEUTRAL:
		return []
	return [ai_faction]

func is_ai_faction(faction: int) -> bool:
	if all_ai:
		return faction == Faction.Type.DELIAN or faction == Faction.Type.PELOPONNESIAN
	return ai_faction != Faction.Type.NEUTRAL and faction == ai_faction
