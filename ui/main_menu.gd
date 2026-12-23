extends Control

@onready var ai_option: OptionButton = $Panel/Margin/VBox/AiOption
@onready var single_button: Button = $Panel/Margin/VBox/SingleButton
@onready var split_button: Button = $Panel/Margin/VBox/SplitButton
@onready var quit_button: Button = $Panel/Margin/VBox/QuitButton

func _ready() -> void:
	ai_option.select(_index_for_ai())
	ai_option.item_selected.connect(_on_ai_selected)
	single_button.pressed.connect(_start_single)
	split_button.pressed.connect(_start_split)
	quit_button.pressed.connect(_quit)

func _index_for_ai() -> int:
	if GameSettings.all_ai:
		return 3
	return _index_for_faction(GameSettings.ai_faction)

func _index_for_faction(faction: Faction.Type) -> int:
	if faction == Faction.Type.DELIAN:
		return 1
	if faction == Faction.Type.PELOPONNESIAN:
		return 2
	return 0

func _faction_for_index(index: int) -> Faction.Type:
	if index == 1:
		return Faction.Type.DELIAN
	if index == 2:
		return Faction.Type.PELOPONNESIAN
	return Faction.Type.NEUTRAL

func _apply_ai_option(index: int) -> void:
	if index == 3:
		GameSettings.all_ai = true
		GameSettings.ai_faction = Faction.Type.NEUTRAL
	else:
		GameSettings.all_ai = false
		GameSettings.ai_faction = _faction_for_index(index)

func _on_ai_selected(index: int) -> void:
	_apply_ai_option(index)

func _start_single() -> void:
	_apply_ai_option(ai_option.selected)
	get_tree().paused = false
	get_tree().change_scene_to_file("res://main_map.tscn")

func _start_split() -> void:
	GameSettings.all_ai = false
	GameSettings.ai_faction = Faction.Type.NEUTRAL
	get_tree().paused = false
	get_tree().change_scene_to_file("res://split_screen.tscn")

func _quit() -> void:
	get_tree().quit()
