extends Control

## Options: display/audio settings, rebinding entry, and resetting bindings or
## save data. Plain default Godot controls.

signal back
signal open_keybinds
signal reset_save

@onready var fullscreen: CheckButton = $Center/VBox/Fullscreen
@onready var vsync: CheckButton = $Center/VBox/Vsync
@onready var volume: HSlider = $Center/VBox/Volume


func _ready() -> void:
	fullscreen.toggled.connect(func(value: bool) -> void: GameState.set_option("fullscreen", value))
	vsync.toggled.connect(func(value: bool) -> void: GameState.set_option("vsync", value))
	volume.value_changed.connect(func(value: float) -> void: GameState.set_option("volume", value))

	$Center/VBox/Nav/KeybindsButton.pressed.connect(func() -> void: open_keybinds.emit())
	$Center/VBox/Nav/BackButton.pressed.connect(func() -> void: back.emit())
	$Center/VBox/Reset/ResetKeybindsButton.pressed.connect(_on_reset_keybinds)
	$Center/VBox/Reset/ResetSaveButton.pressed.connect(_on_reset_save)

	refresh()


func refresh() -> void:
	fullscreen.set_pressed_no_signal(GameState.fullscreen)
	vsync.set_pressed_no_signal(GameState.vsync)
	volume.set_value_no_signal(GameState.volume)


func _on_reset_keybinds() -> void:
	GameState.reset_bindings()


func _on_reset_save() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.dialog_text = "Reset save data? This clears played levels and progress."
	add_child(dialog)
	dialog.confirmed.connect(func() -> void:
		GameState.reset_progress()
		reset_save.emit()
		dialog.queue_free()
	)
	dialog.canceled.connect(func() -> void: dialog.queue_free())
	dialog.popup_centered()