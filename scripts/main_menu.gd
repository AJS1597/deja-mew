extends Control

## Title screen. Plain default Godot controls; signals are wired by Main.

signal new_game
signal load_game
signal open_level_select
signal open_options
signal quit_game

@onready var load_button: Button = $Center/VBox/LoadButton
@onready var quit_button: Button = $Center/VBox/QuitButton


func _ready() -> void:
	$Center/VBox/NewGameButton.pressed.connect(func() -> void: new_game.emit())
	load_button.pressed.connect(func() -> void: load_game.emit())
	$Center/VBox/LevelSelectButton.pressed.connect(func() -> void: open_level_select.emit())
	$Center/VBox/OptionsButton.pressed.connect(func() -> void: open_options.emit())
	quit_button.pressed.connect(func() -> void: quit_game.emit())
	if OS.has_feature("web"):
		quit_button.hide()
	refresh()


func refresh() -> void:
	load_button.disabled = not GameState.has_progress()