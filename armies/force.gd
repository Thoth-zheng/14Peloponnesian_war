class_name Force
extends Area2D

signal amount_changed(amount: int)

const FACTION_COLORS := {
	Faction.Type.NEUTRAL: Color(0.60, 0.60, 0.60),
	Faction.Type.DELIAN: Color(0.18, 0.44, 0.84),
	Faction.Type.PELOPONNESIAN: Color(0.79, 0.25, 0.25),
	Faction.Type.PERSIAN: Color(0.83, 0.65, 0.18),
}

var id = ""
var type
var attacker_faction: Faction.Type = Faction.Type.NEUTRAL:
	set(value):
		attacker_faction = value
		_update_base_color()
var is_dead := false

@export var amount: int = 0:
	set(value):
		amount = value
		_update_label()
		amount_changed.emit(amount)

@onready var label: Label = $Label
@onready var unit_sprite: Sprite2D = $Sprite2D
@onready var base_fill: Sprite2D = $BaseFill

func _ready() -> void:
	_update_label()
	_update_base_color()

func _update_label() -> void:
	if not is_node_ready():
		return
	label.text = str(amount)

func _update_base_color() -> void:
	if not is_node_ready():
		return
	base_fill.modulate = FACTION_COLORS.get(attacker_faction, FACTION_COLORS[Faction.Type.NEUTRAL])

func face_position(world_position: Vector2) -> void:
	if not is_node_ready():
		return
	unit_sprite.flip_h = world_position.x < global_position.x

func get_strength() -> int:
	return amount

func get_faction() -> Faction.Type:
	return attacker_faction

func take_casualties(loss: int) -> void:
	if is_dead:
		return
	amount = maxi(amount - loss, 0)
	if amount <= 0:
		_die()

func _die() -> void:
	if is_dead:
		return
	is_dead = true
	_finish_remove()

func _finish_remove() -> void:
	monitoring = false
	set_deferred("monitorable", false)
	queue_free()
