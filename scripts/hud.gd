class_name GameHUD
extends CanvasLayer

@onready var level_label: Label = $LevelLabel
@onready var ghost_label: Label = $GhostLabel
@onready var hint_label: Label = $HintLabel
@onready var controls_label: Label = $ControlsLabel


func _ready() -> void:
	controls_label.text = _controls_text()


func _controls_text() -> String:
	return "Move %s/%s/%s/%s   %s jump   %s dash   %s grab   %s give up   %s reset   %s pause" % [
		_key(&"move_left"), _key(&"move_right"), _key(&"move_up"), _key(&"move_down"),
		_key(&"jump"), _key(&"dash"), _key(&"grab"), _key(&"give_up"),
		_key(&"reset"), _key(&"pause"),
	]


func _key(action: StringName) -> String:
	var events := InputMap.action_get_events(action)
	if events.is_empty():
		return "?"
	var event := events[0]
	if event is InputEventKey:
		return GameState.key_text(event.keycode if event.keycode != 0 else event.physical_keycode)
	return "?"


func set_level(level_number: int, level_count: int, level_title: String = "") -> void:
	var text := "Level %d / %d" % [level_number, level_count]
	if not level_title.is_empty():
		text += "  -  " + level_title
	level_label.text = text


func set_ghosts(placed: int, total: int) -> void:
	ghost_label.visible = total > 0
	ghost_label.text = "Ghosts %d / %d" % [placed, total]


func set_hint(text: String) -> void:
	hint_label.text = text
	hint_label.visible = not text.is_empty()
