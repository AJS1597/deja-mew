extends Control

## In-level pause screen. The tree is paused while this is visible, so the
## player, ghost replays and level recording are all frozen. This Control runs
## with PROCESS_MODE_ALWAYS so it still works.

signal resume
signal rebind_controls
signal reset_level
signal to_level_select
signal to_main_menu
signal quit_game

@onready var quit_button: Button = $Center/VBox/QuitButton


func _ready() -> void:
	$Center/VBox/ResumeButton.pressed.connect(func() -> void: resume.emit())
	$Center/VBox/RebindButton.pressed.connect(func() -> void: rebind_controls.emit())
	$Center/VBox/ResetButton.pressed.connect(func() -> void: reset_level.emit())
	$Center/VBox/LevelSelectButton.pressed.connect(func() -> void: to_level_select.emit())
	$Center/VBox/MainMenuButton.pressed.connect(func() -> void: to_main_menu.emit())
	quit_button.pressed.connect(func() -> void: quit_game.emit())
	if OS.has_feature("web"):
		quit_button.hide()