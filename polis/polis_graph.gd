@tool
class_name PolisGraph
extends Node2D

const LINE_COLOR := Color(0.14, 0.14, 0.14, 0.75)
const LINE_WIDTH := 1.8

var polises: Array[Polis] = []
var by_id: Dictionary = {}

func build(nodes: Array[Polis], links: Dictionary) -> void:
	polises.clear()
	by_id.clear()

	for p in nodes:
		p.neighbours.clear()
		if p.id == "":
			_report_error("Polis has empty id")
			continue
		if by_id.has(p.id):
			_report_error("Duplicate Polis id: %s" % p.id)
			continue
		by_id[p.id] = p
		polises.append(p)

	for from_id in links:
		var a: Polis = by_id.get(from_id)
		if a == null:
			_report_error("Unknown Polis id: %s" % from_id)
			continue
		for to_id in links[from_id]:
			var b: Polis = by_id.get(to_id)
			if b == null:
				_report_error("Unknown Polis id: %s" % to_id)
				continue
			add_edge(a, b)

	queue_redraw()

func _report_error(message: String) -> void:
	# While editing, a node may legitimately have an empty or not-yet-finished
	# id. Avoid repeating the same error every editor frame.
	if not Engine.is_editor_hint():
		push_error(message)

func add_edge(a: Polis, b: Polis) -> void:
	if a == b:
		return
	if not a.neighbours.has(b):
		a.neighbours.append(b)
	if not b.neighbours.has(a):
		b.neighbours.append(a)

func get_polis(id: String) -> Polis:
	return by_id.get(id)

func is_neighbour(a: Polis, b: Polis) -> bool:
	return a.neighbours.has(b)

func _process(_delta: float) -> void:
	if Engine.is_editor_hint():
		queue_redraw()

func _draw() -> void:
	for a in polises:
		for b in a.neighbours:
			if a.id < b.id:
				draw_line(to_local(a.global_position), to_local(b.global_position), LINE_COLOR, LINE_WIDTH, true)
