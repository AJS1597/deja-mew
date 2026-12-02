extends Control

## Rebinding screen: one row per action with its current key. Pressing a row's
## button captures the next key and applies it immediately (saved by GameState).

signal back

@onready var list: VBoxContainer = $Margin/VBox/Scroll/List


func _ready() -> void:
	$Margin/VBox/Buttons/ResetButton.pressed.connect(_on_reset)
	$Margin/VBox/Buttons/BackButton.pressed.connect(func() -> void: back.emit())


func refresh() -> void:
	_cancel_listen()
	for child in list.get_children():
		list.remove_child(child)
		child.queue_free()

	for action in GameState.REBINDABLE:
		var row := HBoxContainer.new()

		var label := Label.new()
		label.text = GameState.ACTION_LABELS.get(action, String(action))
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)

		var button := Button.new()
		button.custom_minimum_size = Vector2(120, 0)
		button.text = GameState.binding_text(action)
		button.pressed.connect(_on_rebind_pressed.bind(action, button))
		row.add_child(button)

		list.add_child(row)


func _on_rebind_pressed(action: StringName, button: Button) -> void:
	_cancel_listen()
	_listening = action
	_listening_button = button
	button.text = "Press a key..."


func _cancel_listen() -> void:
	if _listening != &"" and is_instance_valid(_listening_button):
		_listening_button.text = GameState.binding_text(_listening)
	_listening = &""
	_listening_button = null


func _input(event: InputEvent) -> void:
	if _listening == &"" or not visible:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_ESCAPE:
			_cancel_listen()
		else:
			GameState.rebind(_listening, event)
			_listening = &""
			_listening_button = null
			refresh()
		get_viewport().set_input_as_handled()


func _on_reset() -> void:
	GameState.reset_bindings()
	refresh()


var _listening: StringName = &""
var _listening_button: Button = null