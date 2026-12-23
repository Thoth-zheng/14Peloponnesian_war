extends Node

const ACTION_INTERVAL := 4.0
const FIRST_ACTION_DELAY := 2.5
# If the nearest enemy is within this many steps, attack it regardless of any
# closer neutral target. Only when the enemy is farther away does a neutral
# target become preferred.
const ENEMY_PRIORITY_DISTANCE := 2

var _timers: Dictionary = {}

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	for faction in GameSettings.get_ai_factions():
		if not _timers.has(faction):
			_timers[faction] = FIRST_ACTION_DELAY
		_timers[faction] -= delta
		if _timers[faction] > 0.0:
			continue
		_timers[faction] = ACTION_INTERVAL
		_take_action(faction)

func _take_action(ai_faction: int) -> void:
	var pick := _choose_action(ai_faction)
	if pick.is_empty():
		return
	var source: Polis = pick["source"]
	var next_step: Polis = pick["next"]
	source.send_army_to(next_step)

func _choose_action(ai_faction: int) -> Dictionary:
	var main_map := get_parent()
	if main_map == null:
		return {}

	var graph := main_map.get_node_or_null("PolisGraph")
	if graph == null:
		return {}

	var army_layer := main_map.get_node_or_null("Armies")
	var sources: Array = []
	for source in graph.polises:
		if not _is_source_ready(source, ai_faction):
			continue
		if not source.is_sea_zone() and _is_under_attack(source, ai_faction, army_layer):
			continue
		sources.append(source)
	if sources.is_empty():
		return {}

	var candidates: Array = []
	for source in sources:
		candidates.append_array(_find_candidates(source, ai_faction))
	if candidates.is_empty():
		return {}

	var enemy_candidates: Array = []
	var neutral_candidates: Array = []
	var nearest_enemy_distance := 1e9
	for candidate in candidates:
		var target: Polis = candidate["target"]
		if target.get_faction() == Faction.Type.NEUTRAL:
			neutral_candidates.append(candidate)
		else:
			enemy_candidates.append(candidate)
			nearest_enemy_distance = minf(nearest_enemy_distance, candidate["distance"])

	var pool: Array
	if not enemy_candidates.is_empty() and nearest_enemy_distance <= ENEMY_PRIORITY_DISTANCE:
		pool = enemy_candidates
	elif not neutral_candidates.is_empty():
		pool = neutral_candidates
	else:
		pool = enemy_candidates

	if pool == enemy_candidates:
		var adjacent_enemy_cities: Array = []
		var adjacent_enemy_seas: Array = []
		for candidate in enemy_candidates:
			if candidate["distance"] != 1:
				continue
			var target: Polis = candidate["target"]
			if target.is_sea_zone():
				adjacent_enemy_seas.append(candidate)
			else:
				adjacent_enemy_cities.append(candidate)
		if not adjacent_enemy_cities.is_empty():
			pool = adjacent_enemy_cities
		elif not adjacent_enemy_seas.is_empty():
			pool = adjacent_enemy_seas

	# Sort by priority: full cities before sea fleets, then higher population,
	# then nearer targets. Randomly pick among the top 3 so the AI is not fully
	# deterministic while still respecting the main priority order.
	pool.sort_custom(Callable(self, "_is_better_candidate"))
	var top_count := mini(3, pool.size())
	return pool[randi() % top_count]

func _is_source_ready(source: Polis, ai_faction: int) -> bool:
	if source.get_faction() != ai_faction or source.population_now <= 0:
		return false
	if source.is_sea_zone():
		return true
	return source.population_now >= source.population_max

func _is_under_attack(city: Polis, ai_faction: int, army_layer: Node) -> bool:
	if army_layer == null:
		return false
	for unit in army_layer.get_children():
		if unit is Army:
			if not unit.is_dead and unit.attacker_faction != ai_faction and unit.target == city:
				return true
		elif unit is Fleet:
			if not unit.is_dead and unit.attacker_faction != ai_faction and unit.target == city:
				return true
	return false

func _is_better_candidate(a: Dictionary, b: Dictionary) -> bool:
	var a_source: Polis = a["source"]
	var b_source: Polis = b["source"]
	var a_target: Polis = a["target"]
	var b_target: Polis = b["target"]

	var a_class := 1 if a_source.is_sea_zone() else 0
	var b_class := 1 if b_source.is_sea_zone() else 0
	if a_class != b_class:
		return a_class < b_class
	if a_source.population_now != b_source.population_now:
		return a_source.population_now > b_source.population_now
	if a["distance"] != b["distance"]:
		return a["distance"] < b["distance"]
	if a_source.id != b_source.id:
		return a_source.id < b_source.id
	return a_target.id < b_target.id

func _find_candidates(source: Polis, ai_faction: int) -> Array:
	var candidates: Array = []
	var queue: Array = [source]
	var came_from := {source: null}
	var distance := {source: 0}
	var seen_targets := {}
	var head := 0

	# BFS only through friendly nodes. Those nodes may have zero population
	# (for example a friendly sea zone with no fleet yet), so they can still
	# be used as transit stages toward a border target.
	while head < queue.size():
		var current: Polis = queue[head]
		head += 1
		var current_distance: int = distance[current]

		for neighbour in current.neighbours:
			if neighbour.get_faction() == ai_faction:
				if not distance.has(neighbour):
					distance[neighbour] = current_distance + 1
					came_from[neighbour] = current
					queue.append(neighbour)
				continue

			if seen_targets.has(neighbour):
				continue
			seen_targets[neighbour] = true

			candidates.append({
				"source": source,
				"target": neighbour,
				"next": _first_step(source, neighbour, current, came_from),
				"distance": current_distance + 1,
			})

	return candidates

func _first_step(source: Polis, target: Polis, predecessor: Polis, came_from: Dictionary) -> Polis:
	var step: Polis = target
	var cursor: Polis = predecessor
	while cursor != source:
		step = cursor
		cursor = came_from[cursor]
	return step
