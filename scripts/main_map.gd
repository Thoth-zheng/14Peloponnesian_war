@tool
extends Node2D

const CLICK_RADIUS := 38.0

@export var polis_scale := 0.45
@export var sea_zone_scale := 0.7

@export var army_scale := 0.18
@export var army_scale_min := 0.12
@export var army_scale_amount_max := 60

## 当前参战方；只有这些阵营的城邦会增长人口并允许被选中。
@export var participating_factions: Array[int] = [Faction.Type.DELIAN, Faction.Type.PELOPONNESIAN]

@onready var polis_root: Node2D = $Polis
@onready var graph: PolisGraph = $PolisGraph
@onready var army_layer: Node2D = $Armies

var _selected: Polis = null
var _dragging := false
var _drag_line: Line2D

func _ready() -> void:
	var nodes := _collect_polises()
	_apply_polis_visuals(nodes)
	graph.build(nodes, _collect_links(nodes))
	if Engine.is_editor_hint():
		return

	set_process_unhandled_input(true)
	_create_drag_visuals()
	army_layer.child_entered_tree.connect(_on_army_added)
	for p in nodes:
		var button := p.get_node_or_null("Button") as TextureButton
		if button != null:
			button.button_down.connect(_start_drag.bind(p))

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		var nodes := _collect_polises()
		_apply_polis_visuals(nodes)
		graph.build(nodes, _collect_links(nodes))

func is_participating_faction(faction_id: int) -> bool:
	return participating_factions.has(faction_id)

func _collect_links(nodes: Array[Polis]) -> Dictionary:
	var links := {}
	for p in nodes:
		if p.id != "" and not p.neighbour_ids.is_empty():
			links[p.id] = p.neighbour_ids
	return links

func _collect_polises() -> Array[Polis]:
	var nodes: Array[Polis] = []
	for child in polis_root.get_children():
		if child is Polis:
			nodes.append(child)
	return nodes

func _apply_polis_visuals(nodes: Array[Polis]) -> void:
	for child in nodes:
		var s := polis_scale
		if child.is_sea_zone():
			s = sea_zone_scale
		elif child.population_max >= 80:
			s = polis_scale
		elif child.population_max >= 50:
			s = polis_scale - 0.1
		elif child.population_max >= 30:
			s = polis_scale - 0.15
		else:
			s = polis_scale - 0.2
		var target := Vector2(s, s)
		if not child.scale.is_equal_approx(target):
			child.scale = target

func _on_army_added(node: Node) -> void:
	if node is Force:
		node.amount_changed.connect(_on_army_amount_changed.bind(node))
		_apply_army_scale(node)

func _on_army_amount_changed(_amount: int, army: Force) -> void:
	_apply_army_scale(army)

func _apply_army_scale(army: Force) -> void:
	var t := clampf(float(army.amount) / float(army_scale_amount_max), 0.0, 1.0)
	var s := lerpf(army_scale_min, army_scale, t)
	army.scale = Vector2(s, s)

func _create_drag_visuals() -> void:
	_drag_line = Line2D.new()
	_drag_line.width = 2.5
	_drag_line.antialiased = true
	_drag_line.visible = false
	graph.add_child(_drag_line)

func _input(event: InputEvent) -> void:
	if not _dragging:
		return
	if event is InputEventMouseMotion:
		_update_drag(get_global_mouse_position())
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed:
		_end_drag(get_global_mouse_position())

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		_clear_selection()

func _start_drag(polis: Polis) -> void:
	if not is_participating_faction(polis.get_faction()):
		return
	if GameSettings.is_ai_faction(polis.get_faction()):
		return
	_clear_selection()
	_selected = polis
	_selected.set_selected(true)
	_dragging = true
	_drag_line.visible = true
	_update_drag(get_global_mouse_position())

func _update_drag(pos: Vector2) -> void:
	if _selected == null:
		return

	var target := _polis_at(pos)
	var valid_target := (
		target != null
		and target != _selected
		and _selected.is_neighbour(target)
		and _selected.population_now > 0
	)

	_drag_line.points = PackedVector2Array([
		_drag_line.to_local(_selected.global_position),
		_drag_line.to_local(pos),
	])
	_drag_line.default_color = Color(0.45, 0.85, 0.35, 0.95) if valid_target else Color(0.95, 0.75, 0.2, 0.9)

func _end_drag(pos: Vector2) -> void:
	var target := _polis_at(pos)
	if (
		_selected != null
		and _selected.population_now > 0
		and target != null
		and target != _selected
		and _selected.is_neighbour(target)
	):
		_selected.send_army_to(target)
		_clear_selection()
	else:
		_hide_drag_visuals()

	_dragging = false

func _clear_selection() -> void:
	if _selected != null:
		_selected.set_selected(false)
	_selected = null
	_hide_drag_visuals()

func _hide_drag_visuals() -> void:
	if _drag_line != null:
		_drag_line.clear_points()
		_drag_line.visible = false

func _polis_at(pos: Vector2) -> Polis:
	var best: Polis = null
	var best_distance := CLICK_RADIUS
	for p in graph.polises:
		var distance := p.global_position.distance_to(pos)
		if distance <= best_distance:
			best_distance = distance
			best = p
	return best
