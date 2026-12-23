@tool
class_name Polis

extends Node2D

const ARMY_SCENE := preload("res://armies/army.tscn")
const FLEET_SCENE := preload("res://armies/fleet.tscn")
const FILL_COLORS := {
	Faction.Type.NEUTRAL: Color(0.60, 0.60, 0.60),
	Faction.Type.DELIAN: Color(0.18, 0.44, 0.84),
	Faction.Type.PELOPONNESIAN: Color(0.79, 0.25, 0.25),
	Faction.Type.PERSIAN: Color(0.83, 0.65, 0.18),
}
const POPULATION_REFILL_TIME := 60.0
const SELECT_RADIUS := 33.0
const SELECT_COLOR := Color(1.0, 0.82, 0.25)
const LABEL_RASTER_SCALE := 4

@export var id: String = "":
	set(value):
		id = value
		_update_name()

## 城邦当前所属阵营；中立表示未参战。
@export var faction: Faction.Type = Faction.Type.NEUTRAL:
	set(value):
		faction = value
		_update_fill()

@export var neighbour_ids: Array[String] = []

@export var population_max: int = 100:
	set(value):
		population_max = value
		_update_population_label()

@export var population_now: int = 0:
	set(value):
		population_now = value
		_update_population_label()

@onready var fill: Sprite2D = $Fill
@onready var population_label: Label = $Population
@onready var name_label: Label = $Name




var _population_progress: float = 0.0
var _main_map: Node = null

var navy: int = 0

var neighbours: Array[Polis] = []

var _is_selected: bool = false

func _ready() -> void:
	_main_map = _find_main_map()
	_update_name()
	_update_fill()
	_update_population_label()
	if Engine.is_editor_hint():
		return
	_population_progress = 0.0
	_crisp_labels.call_deferred()

func _crisp_labels() -> void:
	if not is_inside_tree():
		return
	for label in [name_label, population_label]:
		var font_size: int = label.get_theme_font_size("font_size")
		var outline_size: int = label.get_theme_constant("outline_size")
		label.add_theme_font_size_override("font_size", font_size * LABEL_RASTER_SCALE)
		label.add_theme_constant_override("outline_size", outline_size * LABEL_RASTER_SCALE)
		label.pivot_offset = label.size * 0.5
		label.scale = Vector2.ONE / float(LABEL_RASTER_SCALE)
	population_label.resized.connect(_center_population_label)

func _center_population_label() -> void:
	population_label.pivot_offset = population_label.size * 0.5

func _find_main_map() -> Node:
	var node: Node = get_parent()
	while node != null:
		if node.has_method("is_participating_faction"):
			return node
		node = node.get_parent()
	return null

func is_participating() -> bool:
	if _main_map == null:
		return false
	return _main_map.is_participating_faction(faction)

func _update_fill() -> void:
	if not is_node_ready():
		return
	fill.modulate = FILL_COLORS.get(faction, FILL_COLORS[Faction.Type.NEUTRAL])

func _update_name() -> void:
	if not is_node_ready():
		return
	name_label.text = id.capitalize()

func _update_population_label() -> void:
	if not is_node_ready():
		return
	population_label.text = "%d/%d" % [population_now, population_max]
	if not Engine.is_editor_hint():
		# The label is scaled for crisper text; keep its pivot at the new center
		# when the text width changes (for example, 50/80 -> 0/80).
		population_label.pivot_offset = population_label.size * 0.5

func _draw() -> void:
	if _is_selected:
		draw_arc(Vector2.ZERO, SELECT_RADIUS, 0.0, TAU, 48, SELECT_COLOR, 2.5, true)

func set_selected(value: bool) -> void:
	if value and not is_participating():
		return
	_is_selected = value
	queue_redraw()

func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return
	if population_now < population_max and is_participating():
		var rate := float(population_max) / POPULATION_REFILL_TIME
		_population_progress += rate * delta
		var gain := int(_population_progress)
		if gain > 0:
			_population_progress -= gain
			population_now = mini(population_now + gain, population_max)

func is_neighbour(target: Polis) -> bool:
	return neighbours.has(target)

func is_sea_zone() -> bool:
	return false

func send_army_to(target: Polis) -> bool:
	if target == self or not is_neighbour(target) or population_now <= 0:
		return false

	var fleet_mode := is_sea_zone() or target.is_sea_zone()
	var spend := population_now
	var payload := population_now

	# 城邦下海时，2 点人口折成 1 点海军；保留不足 2 点的零头。
	if fleet_mode and not is_sea_zone():
		payload = spend / 2
		spend = payload * 2
		if payload <= 0:
			return false

	population_now -= spend
	_population_progress = 0.0
	_update_population_label()

	var unit = ARMY_SCENE.instantiate()
	if fleet_mode:
		unit = FLEET_SCENE.instantiate()
	unit.amount = payload
	unit.attacker_faction = faction
	unit.target = target

	var layer: Node = get_tree().get_first_node_in_group("army_layer")
	if layer == null:
		layer = get_parent()
	layer.add_child(unit)
	unit.global_position = global_position
	unit.travel()
	return true

func get_strength() -> int:
	return population_now

func get_faction() -> Faction.Type:
	return faction

func take_casualties(loss: int) -> void:
	population_now = maxi(population_now - loss, 0)
	_update_population_label()

func reinforce(amount: int) -> void:
	population_now += amount
	_update_population_label()

func attacked(attacker: Polis):
	pass

func move_to(target: Polis):
	pass
