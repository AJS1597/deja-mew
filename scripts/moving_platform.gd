@tool
class_name MovingPlatform
extends AnimatableBody2D

## A buildable moving platform. Paint its shape with the `Tiles` TileMapLayer
## (the same grass atlas the levels use) and give it a path with `waypoints`;
## the collision is generated automatically from the painted tiles, so you no
## longer need to make a unique AnimationLibrary per instance.
##
## With `buttons` set the platform is powered while the button(s) are held and
## rewinds to the start after a short delay. With no buttons, `auto_start` makes
## it move on its own.

@export_group("Path")
## Path points in pixels, relative to the platform's start position. The
## platform rests on the first point and travels along the rest.
@export var waypoints: PackedVector2Array = PackedVector2Array([Vector2.ZERO, Vector2(0, -64)])
## Seconds to travel the whole path once.
@export var travel_time: float = 3.0

@export_group("Trigger")
## Buttons that power the platform. Empty means it never moves unless auto_start.
@export var buttons: Array[PressureButton] = []
@export var require_all_buttons: bool = false
## Move on its own, for platforms that have no button.
@export var auto_start: bool = false
@export var rewind_delay: float = 2.0
@export var rewind_speed: float = 1.0

@export_group("Visual")
## TileMapLayer whose painted tiles are the platform's look and collision.
@export var tiles_path: NodePath = ^"Tiles"
## Optional TileMapLayer of spikes on the platform (drawn flat, kills the player).
## Its kill areas are children so they move with the platform.
@export var spikes_path: NodePath = ^"Spikes"

var _start := Vector2.ZERO
var _progress := 0.0
var _direction := 1.0
var _release_timer := 0.0


func _ready() -> void:
	_start = position
	_rebuild_collision()
	if Engine.is_editor_hint():
		var tiles := _tiles()
		if tiles != null and not tiles.changed.is_connected(_rebuild_collision):
			tiles.changed.connect(_rebuild_collision)
		_apply_progress(0.0)
		return
	add_to_group("resettable")
	_setup_spike_hazards()
	for button in buttons:
		if button != null:
			button.pressed_changed.connect(_on_button_changed)
	reset_state()


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	if _is_powered():
		_release_timer = 0.0
		_progress += delta / maxf(travel_time, 0.001) * _direction
		if _progress >= 1.0:
			_progress = 1.0
			_direction = -1.0
		elif _progress <= 0.0:
			_progress = 0.0
			_direction = 1.0
	elif _release_timer > 0.0:
		_release_timer = maxf(_release_timer - delta, 0.0)
	elif _progress > 0.0:
		_progress = move_toward(_progress, 0.0, delta * rewind_speed / maxf(travel_time, 0.001))
		if _progress <= 0.0:
			_direction = 1.0

	_apply_progress(_progress)


func _is_powered() -> bool:
	if buttons.is_empty():
		return auto_start
	var any_pressed := false
	var all_pressed := true
	for button in buttons:
		if button == null:
			continue
		any_pressed = any_pressed or button.is_pressed
		all_pressed = all_pressed and button.is_pressed
	return all_pressed if require_all_buttons else any_pressed


func _on_button_changed(_is_pressed: bool) -> void:
	if not _is_powered():
		_release_timer = rewind_delay


func _apply_progress(progress: float) -> void:
	position = _start + _sample_path(clampf(progress, 0.0, 1.0))


## Walks the polyline by distance so the platform keeps a constant speed across
## segments of different lengths.
func _sample_path(progress: float) -> Vector2:
	var count := waypoints.size()
	if count == 0:
		return Vector2.ZERO
	if count == 1:
		return waypoints[0]

	var total := 0.0
	var lengths := PackedFloat32Array()
	for i in range(count - 1):
		var length := waypoints[i].distance_to(waypoints[i + 1])
		lengths.append(length)
		total += length
	if total <= 0.0:
		return waypoints[0]

	var target := progress * total
	var travelled := 0.0
	for i in range(count - 1):
		if travelled + lengths[i] >= target or i == count - 2:
			var t := (target - travelled) / maxf(lengths[i], 0.001)
			return waypoints[i].lerp(waypoints[i + 1], clampf(t, 0.0, 1.0))
		travelled += lengths[i]
	return waypoints[count - 1]


func _tiles() -> TileMapLayer:
	return get_node_or_null(tiles_path) as TileMapLayer


## Rebuilds one rectangle collision per painted tile so the platform is solid
## without hand-placing shapes. Runs in the editor too, so collision follows the
## tilemap live; the shapes are not saved (generated on load).
func _rebuild_collision() -> void:
	for child in get_children():
		if child is CollisionShape2D and child.name.begins_with("AutoShape"):
			remove_child(child)
			child.free()

	var tiles := _tiles()
	if tiles == null or tiles.tile_set == null:
		return
	var tile_size := Vector2(tiles.tile_set.tile_size)
	for cell in tiles.get_used_cells():
		var shape := RectangleShape2D.new()
		shape.size = tile_size
		var collider := CollisionShape2D.new()
		collider.name = "AutoShape"
		collider.shape = shape
		collider.position = Vector2(cell) * tile_size + tile_size * 0.5
		add_child(collider)


## Spawns a kill area per spike tile so they move with the platform and are
## picked up by the level's hazard wiring. The spike tiles are visual only.
func _setup_spike_hazards() -> void:
	var spikes := get_node_or_null(spikes_path) as TileMapLayer
	if spikes == null:
		return
	spikes.collision_enabled = false
	var tile_size := Vector2(16, 16)
	if spikes.tile_set != null:
		tile_size = Vector2(spikes.tile_set.tile_size)
	for cell in spikes.get_used_cells():
		var hazard := Area2D.new()
		hazard.set_script(load("res://scripts/hazard.gd"))
		hazard.position = Vector2(cell) * tile_size + tile_size * 0.5
		var shape := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = tile_size
		shape.shape = rect
		hazard.add_child(shape)
		add_child(hazard)


## Called by Level on reset and on ready.
func reset_state() -> void:
	_progress = 0.0
	_direction = 1.0
	_release_timer = 0.0
	position = _start
