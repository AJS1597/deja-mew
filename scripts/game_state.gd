extends Node

## Persistent state and input.
##
## Holds played-level progress, display/audio options and keybindings, saved to
## `user://save.cfg` (ConfigFile). On the web this file lives in IndexedDB.
## Registered as the `GameState` autoload.

const SAVE_PATH := "user://save.cfg"

## Actions the options screen can rebind.
const REBINDABLE := [
	&"move_left", &"move_right", &"move_up", &"move_down",
	&"jump", &"dash", &"grab", &"give_up", &"reset", &"pause",
]

const ACTION_LABELS := {
	&"move_left": "Move Left",
	&"move_right": "Move Right",
	&"move_up": "Move Up",
	&"move_down": "Move Down",
	&"jump": "Jump",
	&"dash": "Dash",
	&"grab": "Grab",
	&"give_up": "Give Up",
	&"reset": "Reset Level",
	&"pause": "Pause",
}

## Level numbers the player has started at least once (1-based).
var played: Array[int] = []
## Level number to resume from with "Load Game".
var current_level: int = 1

var fullscreen: bool = false
var vsync: bool = true
var volume: float = 1.0

## Snapshot of the project's default bindings, taken before saved binds apply.
var _defaults: Dictionary = {}


func _ready() -> void:
	_snapshot_defaults()
	load_data()
	apply_options()


# --- Progress -------------------------------------------------------------

func has_progress() -> bool:
	return not played.is_empty()


func is_played(level_number: int) -> bool:
	return played.has(level_number)


func mark_level_played(level_number: int) -> void:
	if level_number < 1:
		return
	if not played.has(level_number):
		played.append(level_number)
		played.sort()
	save_data()


func set_current_level(level_number: int) -> void:
	current_level = maxi(level_number, 1)
	save_data()


func mark_all_played(count: int) -> void:
	played = []
	for number in range(1, count + 1):
		played.append(number)
	save_data()


func reset_progress() -> void:
	played.clear()
	current_level = 1
	save_data()


# --- Options --------------------------------------------------------------

func set_option(option: String, value: Variant) -> void:
	set(option, value)
	apply_options()
	save_data()


func apply_options() -> void:
	DisplayServer.window_set_mode(
		DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	)
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED
	)
	var bus := AudioServer.get_bus_index("Master")
	if bus >= 0:
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(volume, 0.0001)))


# --- Keybindings ----------------------------------------------------------

func binding_text(action: StringName) -> String:
	var events := InputMap.action_get_events(action)
	if events.is_empty():
		return "Unbound"
	var event := events[0]
	if event is InputEventKey:
		return key_text(event.keycode if event.keycode != 0 else event.physical_keycode)
	return "?"


func key_text(code: int) -> String:
	match code:
		KEY_LEFT:
			return "Left"
		KEY_RIGHT:
			return "Right"
		KEY_UP:
			return "Up"
		KEY_DOWN:
			return "Down"
		KEY_ESCAPE:
			return "Esc"
		KEY_SPACE:
			return "Space"
		KEY_TAB:
			return "Tab"
		KEY_ENTER:
			return "Enter"
	return OS.get_keycode_string(code)


## Replaces an action's binding with the pressed key in [param event].
func rebind(action: StringName, event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var code: int = event.keycode if event.keycode != 0 else event.physical_keycode
	if code == 0:
		return
	var binding := InputEventKey.new()
	binding.keycode = code
	InputMap.action_erase_events(action)
	InputMap.action_add_event(action, binding)
	save_data()


func reset_bindings() -> void:
	for action in REBINDABLE:
		InputMap.action_erase_events(action)
		for event in _defaults.get(action, []):
			InputMap.action_add_event(action, event)
	save_data()


func _snapshot_defaults() -> void:
	_defaults.clear()
	for action in REBINDABLE:
		if InputMap.has_action(action):
			_defaults[action] = InputMap.action_get_events(action).duplicate(true)


# --- Save / load ----------------------------------------------------------

func save_data() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("progress", "played", played)
	cfg.set_value("progress", "current", current_level)
	cfg.set_value("options", "fullscreen", fullscreen)
	cfg.set_value("options", "vsync", vsync)
	cfg.set_value("options", "volume", volume)
	for action in REBINDABLE:
		var events := InputMap.action_get_events(action)
		if events.is_empty():
			continue
		var event := events[0]
		if event is InputEventKey:
			var code: int = event.keycode if event.keycode != 0 else event.physical_keycode
			cfg.set_value("input", String(action), code)
	var err := cfg.save(SAVE_PATH)
	if err != OK:
		push_warning("Could not save %s (%s)" % [SAVE_PATH, error_string(err)])


func load_data() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return

	played.clear()
	for value in cfg.get_value("progress", "played", []):
		played.append(int(value))
	played.sort()
	current_level = maxi(int(cfg.get_value("progress", "current", 1)), 1)

	fullscreen = bool(cfg.get_value("options", "fullscreen", false))
	vsync = bool(cfg.get_value("options", "vsync", true))
	volume = float(cfg.get_value("options", "volume", 1.0))

	_apply_saved_bindings(cfg)


func _apply_saved_bindings(cfg: ConfigFile) -> void:
	for action in REBINDABLE:
		var key := String(action)
		if not cfg.has_section_key("input", key):
			continue
		var code := int(cfg.get_value("input", key, 0))
		if code == 0:
			continue
		var binding := InputEventKey.new()
		binding.keycode = code
		InputMap.action_erase_events(action)
		InputMap.action_add_event(action, binding)