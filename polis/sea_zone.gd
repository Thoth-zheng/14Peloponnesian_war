@tool
class_name SeaZone
extends Polis

@onready var fleet_marker: Sprite2D = $FleetMarker

func _process(_delta: float) -> void:
	pass

func _update_population_label() -> void:
	if not is_node_ready():
		return
	population_label.text = str(population_now)
	fleet_marker.visible = population_now > 0

func is_sea_zone() -> bool:
	return true
