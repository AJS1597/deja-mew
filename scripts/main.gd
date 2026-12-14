extends Node

## Shell for the whole game: main menu, level select, options/keybinds, pause,
## and level loading/progression. Owns the screens and the pause state.

const MAIN_MENU_SCENE := preload("res://scenes/ui/main_menu.tscn")
const LEVEL_SELECT_SCENE := preload("res://scenes/ui/level_select.tscn")
const OPTIONS_SCENE := preload("res://scenes/ui/options_menu.tscn")
const KEYBINDS_SCENE := preload("res://scenes/ui/keybinds_menu.tscn")
const PAUSE_SCENE := preload("res://scenes/ui/pause_menu.tscn")

enum Screen { MAIN_MENU, LEVEL_SELECT, OPTIONS, KEYBINDS, PLAYING, PAUSED }

## Populated in main.tscn; edit it in the Inspector.
@export var levels: Array[PackedScene] = []

@onready var level_holder: Node2D = $LevelHolder
@onready var ui: CanvasLayer = $UI

var current_index: int = 0
var current_level: Level = null

var _screen: int = Screen.MAIN_MENU
## Where Options / Keybinds return to.
var _options_return: int = Screen.MAIN_MENU
var _keybinds_return: int = Screen.OPTIONS

var _main_menu: Control
var _level_select: Control
var _options: Control
var _keybinds: Control
var _pause: Control

## Konami code: pressing the directional actions in this order unlocks every
## level in the level select.
const KONAMI := [&"move_up", &"move_up", &"move_down", &"move_down",
	&"move_left", &"move_right", &"move_left", &"move_right"]
var _konami_pos: int = 0


func _ready() -> void:
	if levels.is_empty():
		push_error("Main has no levels assigned.")
	# Main runs while paused (menus); the level subtree must not inherit that.
	level_holder.process_mode = Node.PROCESS_MODE_PAUSABLE
	_build_menus()
	_show(Screen.MAIN_MENU)


func _build_menus() -> void:
	_main_menu = _add_menu(MAIN_MENU_SCENE)
	_main_menu.new_game.connect(_on_new_game)
	_main_menu.load_game.connect(_on_load_game)
	_main_menu.open_level_select.connect(open_level_select)
	_main_menu.open_options.connect(open_options)
	_main_menu.quit_game.connect(quit_game)

	_level_select = _add_menu(LEVEL_SELECT_SCENE)
	_level_select.level_chosen.connect(_on_level_chosen)
	_level_select.back.connect(_back)

	_options = _add_menu(OPTIONS_SCENE)
	_options.back.connect(_back)
	_options.open_keybinds.connect(open_keybinds)
	_options.reset_save.connect(_refresh_main_menu)

	_keybinds = _add_menu(KEYBINDS_SCENE)
	_keybinds.back.connect(_back)

	_pause = _add_menu(PAUSE_SCENE)
	_pause.resume.connect(func() -> void: _show(Screen.PLAYING))
	_pause.rebind_controls.connect(open_keybinds)
	_pause.reset_level.connect(func() -> void: _load_level(current_index))
	_pause.to_level_select.connect(quit_to_level_select)
	_pause.to_main_menu.connect(return_to_main_menu)
	_pause.quit_game.connect(quit_game)


func _add_menu(scene: PackedScene) -> Control:
	var menu := scene.instantiate() as Control
	menu.visible = false
	menu.process_mode = Node.PROCESS_MODE_ALWAYS
	ui.add_child(menu)
	return menu


func _show(next: int) -> void:
	_screen = next
	_main_menu.visible = next == Screen.MAIN_MENU
	_level_select.visible = next == Screen.LEVEL_SELECT
	_options.visible = next == Screen.OPTIONS
	_keybinds.visible = next == Screen.KEYBINDS
	_pause.visible = next == Screen.PAUSED

	var in_level := is_instance_valid(current_level) and current_level.is_inside_tree()
	get_tree().paused = in_level and (
		next == Screen.PAUSED or next == Screen.OPTIONS or next == Screen.KEYBINDS
	)

	match next:
		Screen.MAIN_MENU:
			_main_menu.refresh()
		Screen.LEVEL_SELECT:
			_level_select.refresh(GameState.played, levels.size())
		Screen.OPTIONS:
			_options.refresh()
		Screen.KEYBINDS:
			_keybinds.refresh()


# --- Main menu actions ----------------------------------------------------

func _on_new_game() -> void:
	GameState.reset_progress()
	_load_level(0)


func _on_load_game() -> void:
	_load_level(clampi(GameState.current_level - 1, 0, levels.size() - 1))


func _on_level_chosen(index: int) -> void:
	_load_level(index)


func open_level_select() -> void:
	_free_level()
	_show(Screen.LEVEL_SELECT)


func open_options() -> void:
	_options_return = _screen
	_show(Screen.OPTIONS)


func open_keybinds() -> void:
	_keybinds_return = _screen
	_show(Screen.KEYBINDS)


func _back() -> void:
	match _screen:
		Screen.OPTIONS:
			_show(_options_return)
		Screen.KEYBINDS:
			_show(_keybinds_return)
		Screen.LEVEL_SELECT:
			_show(Screen.MAIN_MENU)


func _refresh_main_menu() -> void:
	_main_menu.refresh()


func return_to_main_menu() -> void:
	_free_level()
	_show(Screen.MAIN_MENU)


func quit_to_level_select() -> void:
	_free_level()
	_show(Screen.LEVEL_SELECT)


func quit_game() -> void:
	# Release the music stream before quitting so it isn't reported as a
	# resource still in use at exit.
	var music := get_node_or_null("Music") as AudioStreamPlayer
	if music != null:
		music.stop()
		music.stream = null
	get_tree().quit()


# --- Level flow -----------------------------------------------------------

func _load_level(index: int) -> void:
	if index < 0 or index >= levels.size():
		return

	_free_level()
	current_index = index
	current_level = levels[index].instantiate() as Level
	if current_level == null:
		push_error("Entry %d in Main.levels is not a Level scene." % index)
		return

	level_holder.add_child(current_level)
	current_level.completed.connect(_on_level_completed)

	GameState.mark_level_played(index + 1)
	GameState.set_current_level(index + 1)

	_show(Screen.PLAYING)


func _free_level() -> void:
	if is_instance_valid(current_level):
		level_holder.remove_child(current_level)
		current_level.queue_free()
	current_level = null


func _on_level_completed() -> void:
	var next := current_index + 1
	if next >= levels.size():
		GameState.mark_all_played(levels.size())
		return_to_main_menu()
		return
	_load_level(next)


# --- Input ----------------------------------------------------------------

## Watches for the Konami code. Uses `_input` (not `_unhandled_input`) so it still
## sees the arrow keys while a UI control has focus, and never marks the event
## handled so normal menu navigation is unaffected.
func _input(event: InputEvent) -> void:
	if event is InputEventKey and (not event.pressed or event.echo):
		return
	for action in [&"move_up", &"move_down", &"move_left", &"move_right"]:
		if not event.is_action_pressed(action):
			continue
		if action == KONAMI[_konami_pos]:
			_konami_pos += 1
			if _konami_pos >= KONAMI.size():
				_konami_pos = 0
				_unlock_all_levels()
		else:
			_konami_pos = 1 if action == KONAMI[0] else 0
		return


func _unlock_all_levels() -> void:
	GameState.mark_all_played(levels.size())
	if _screen == Screen.LEVEL_SELECT:
		_level_select.refresh(GameState.played, levels.size())


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause"):
		match _screen:
			Screen.PLAYING:
				_show(Screen.PAUSED)
				get_viewport().set_input_as_handled()
			Screen.PAUSED:
				_show(Screen.PLAYING)
				get_viewport().set_input_as_handled()
			Screen.OPTIONS, Screen.KEYBINDS:
				_back()
				get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("reset") and _screen == Screen.PLAYING:
		_load_level(current_index)
		get_viewport().set_input_as_handled()