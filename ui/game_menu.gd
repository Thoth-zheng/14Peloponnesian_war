extends CanvasLayer

signal menu_opened
signal menu_closed

const MAIN_SCENE := "res://main_map.tscn"
const SPLIT_SCENE := "res://split_screen.tscn"
const MENU_SCENE := "res://ui/main_menu.tscn"

@onready var resume_button: Button = $Panel/Margin/VBox/ResumeButton
@onready var restart_button: Button = $Panel/Margin/VBox/RestartButton
@onready var mode_button: Button = $Panel/Margin/VBox/ModeButton
@onready var main_menu_button: Button = $Panel/Margin/VBox/MainMenuButton
@onready var quit_button: Button = $Panel/Margin/VBox/QuitButton

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	resume_button.pressed.connect(_close)
	restart_button.pressed.connect(_restart)
	mode_button.pressed.connect(_switch_mode)
	main_menu_button.pressed.connect(_return_to_main_menu)
	quit_button.pressed.connect(_quit)
	_update_mode_button()

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		toggle()
		get_viewport().set_input_as_handled()

func toggle() -> void:
	if visible:
		_close()
	else:
		_open()

func _open() -> void:
	visible = true
	get_tree().paused = true
	resume_button.grab_focus()
	menu_opened.emit()

func _close() -> void:
	visible = false
	get_tree().paused = false
	menu_closed.emit()

func _restart() -> void:
	get_tree().paused = false
	get_tree().reload_current_scene()

func _switch_mode() -> void:
	if not _is_split_mode():
		GameSettings.all_ai = false
		GameSettings.ai_faction = Faction.Type.NEUTRAL
	get_tree().paused = false
	get_tree().change_scene_to_file(MAIN_SCENE if _is_split_mode() else SPLIT_SCENE)

func _update_mode_button() -> void:
	mode_button.text = "Switch to Single Screen" if _is_split_mode() else "Switch to Split-screen"

func _is_split_mode() -> bool:
	if get_tree().current_scene != null:
		return get_tree().current_scene.scene_file_path == SPLIT_SCENE
	return get_parent() != null and get_parent().name == "SplitScreen"

func _return_to_main_menu() -> void:
	get_tree().paused = false
	get_tree().change_scene_to_file(MENU_SCENE)

func _quit() -> void:
	get_tree().quit()
