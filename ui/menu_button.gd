extends CanvasLayer

@onready var button: Button = $MenuButton

func _ready() -> void:
	button.pressed.connect(_on_pressed)
	var menu = _get_menu()
	if menu != null:
		if menu.has_signal("menu_opened"):
			menu.menu_opened.connect(_on_menu_opened)
		if menu.has_signal("menu_closed"):
			menu.menu_closed.connect(_on_menu_closed)

func _get_menu():
	var parent := get_parent()
	if parent == null:
		return null
	return parent.get_node_or_null("GameMenu")

func _on_pressed() -> void:
	var menu = _get_menu()
	if menu != null:
		menu.toggle()

func _on_menu_opened() -> void:
	visible = false

func _on_menu_closed() -> void:
	visible = true
