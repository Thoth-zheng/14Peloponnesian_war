extends CanvasLayer

@onready var _left_label: Label = $Root/LeftLabel
@onready var _right_label: Label = $Root/RightLabel
@onready var _bar_frame: Panel = $Root/BarFrame
@onready var _left_fill: ColorRect = $Root/BarFrame/LeftFill
@onready var _right_fill: ColorRect = $Root/BarFrame/RightFill

var _main_map: Node = null
var _last_peloponnesian := -1
var _last_delian := -1

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		return

	if _main_map == null or not is_instance_valid(_main_map):
		_main_map = _find_main_map()
	if _main_map == null:
		return

	var graph = _main_map.get_node_or_null("PolisGraph")
	if graph == null:
		return

	var peloponnesian := 0
	var delian := 0
	for p in graph.polises:
		if p.is_sea_zone():
			continue
		if p.get_faction() == Faction.Type.PELOPONNESIAN:
			peloponnesian += p.population_max
		elif p.get_faction() == Faction.Type.DELIAN:
			delian += p.population_max

	if peloponnesian == _last_peloponnesian and delian == _last_delian:
		return
	_last_peloponnesian = peloponnesian
	_last_delian = delian

	_left_label.text = "Peloponnesian %d" % peloponnesian
	_right_label.text = "Delian %d" % delian

	var total := peloponnesian + delian
	var width := _bar_frame.size.x - 4.0
	var height := _bar_frame.size.y - 4.0
	var left_width := 0.0 if total <= 0 else width * float(peloponnesian) / float(total)
	var right_width := 0.0 if total <= 0 else width * float(delian) / float(total)

	_left_fill.position = Vector2(2.0, 2.0)
	_left_fill.size = Vector2(left_width, height)
	_right_fill.position = Vector2(2.0 + left_width, 2.0)
	_right_fill.size = Vector2(right_width, height)

func _find_main_map() -> Node:
	var parent := get_parent()
	if parent == null:
		return null
	if parent.has_method("is_participating_faction"):
		return parent
	return parent.get_node_or_null("WorldViewport/MainMap")
