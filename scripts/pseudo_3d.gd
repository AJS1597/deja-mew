class_name Pseudo3D
extends Node2D

## Renders a small 3D "diorama" behind the 2D level.
##
## The level's `TileMapLayer` is extruded into boxes at runtime, and a textured
## floor plane extends the ground far past the room so the level reads as a slice
## of a 3D world. The 2D canvas (tiles, player, ghosts, objects) is drawn on top,
## so gameplay stays pixel-perfect while the 3D provides depth, lighting and
## atmosphere.
##
## Written for the Compatibility (web) renderer: CPU particles only, few lights,
## and no SSAO/SSR/GI/volumetric fog.

const ROOM := Vector2(512.0, 288.0)
const TILE := 16.0
## Top of the bottom border row: the surface the player stands on.
const GROUND_2D_Y := 272.0

@export var tilemap_path: NodePath = ^"../Solid"

@export_group("Camera")
@export var ortho_size: float = 288.0
@export var camera_pitch_degrees: float = 18.0
@export var camera_distance: float = 420.0
@export var camera_x_shift: float = 0.0
@export var camera_y_shift: float = 0.0

@export_group("Terrain")
@export var terrain_depth: float = 34.0
@export var terrain_color: Color = Color(0.56, 0.60, 0.66, 1.0)
@export var terrain_roughness: float = 0.9

@export_group("Floor")
@export var floor_half_width: float = 1700.0
@export var floor_length: float = 900.0
@export var floor_tint: Color = Color(0.66, 0.70, 0.64, 1.0)
## Swap in a grass texture later; when empty a grayscale noise is generated.
@export var floor_texture: Texture2D
@export var floor_texture_world_size: float = 160.0
@export var floor_fade_start: float = 150.0
@export var floor_fade_end: float = 540.0
@export var noise_seed: int = 0
@export var noise_frequency: float = 0.012
@export var noise_gradient: float = 0.35

@export_group("Environment")
@export var ambient_color: Color = Color(0.38, 0.42, 0.55, 1.0)
@export var ambient_energy: float = 0.9
@export var sun_color: Color = Color(1.0, 0.96, 0.88, 1.0)
@export var sun_energy: float = 1.05
@export var sun_rotation_degrees: Vector3 = Vector3(-52.0, -38.0, 0.0)
@export var sun_shadows: bool = false
@export var fog_enabled: bool = true
@export var fog_color: Color = Color(0.10, 0.12, 0.17, 1.0)
@export var fog_density: float = 0.0011
@export var glow_enabled: bool = true
@export var glow_intensity: float = 0.55

@export_group("Player Light")
@export var player_light_enabled: bool = true
@export var player_light_color: Color = Color(1.0, 0.86, 0.62, 1.0)
@export var player_light_energy: float = 2.4
@export var player_light_range: float = 260.0
@export var player_light_offset: Vector3 = Vector3(0.0, -10.0, 26.0)

@onready var display: Sprite2D = $ViewportDisplay
@onready var viewport: SubViewport = $SubViewport
@onready var camera: Camera3D = $SubViewport/Camera3D
@onready var generated: Node3D = $SubViewport/Generated

var _player: Node2D
var _player_light: OmniLight3D
var _floor_mesh: MeshInstance3D
var _terrain_mesh: MultiMeshInstance3D


func _ready() -> void:
	display.texture = viewport.get_texture()
	_configure_environment()
	_place_camera()
	_build_floor()
	_build_terrain()
	_setup_player_light()


func _process(_delta: float) -> void:
	if _player_light != null and _player != null and is_instance_valid(_player):
		_player_light.position = _to_3d(_player.global_position) + player_light_offset


## Rebuilds the generated geometry from the tilemap. Call after editing tiles.
func rebuild() -> void:
	for child in generated.get_children():
		child.queue_free()
	_build_floor()
	_build_terrain()


func _configure_environment() -> void:
	var we := $SubViewport/WorldEnvironment as WorldEnvironment
	if we == null:
		return
	var env := we.environment
	if env == null:
		env = Environment.new()
		we.environment = env

	var sun := $SubViewport/Sun as DirectionalLight3D
	if sun != null:
		sun.light_color = sun_color
		sun.light_energy = sun_energy
		sun.rotation_degrees = sun_rotation_degrees
		sun.shadow_enabled = sun_shadows

	# Clear to transparent so the 2D Background ColorRect shows through.
	env.background_mode = Environment.BG_CLEAR_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ambient_color
	env.ambient_light_energy = ambient_energy
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.fog_enabled = fog_enabled
	env.fog_light_color = fog_color
	env.fog_density = fog_density
	# Compatibility has no HDR, so keep glow gentle.
	env.glow_enabled = glow_enabled
	env.glow_intensity = glow_intensity
	env.glow_strength = 1.0
	env.glow_bloom = 0.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN


func _place_camera() -> void:
	var pitch := deg_to_rad(camera_pitch_degrees)
	var target := Vector3(ROOM.x * 0.5, -ROOM.y * 0.5, 0.0)
	var direction := Vector3(0.0, -sin(pitch), -cos(pitch))
	var position := target - direction * camera_distance
	position.x += camera_x_shift
	position.y += camera_y_shift

	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = ortho_size
	camera.position = position
	camera.rotation = Vector3(-pitch, 0.0, 0.0)
	camera.near = 1.0
	camera.far = camera_distance + floor_length + 3000.0


func _build_floor() -> void:
	var plane := PlaneMesh.new()
	plane.size = Vector2(floor_half_width * 2.0, floor_length)

	_floor_mesh = MeshInstance3D.new()
	_floor_mesh.name = "Floor"
	_floor_mesh.mesh = plane
	_floor_mesh.material_override = _make_floor_material()
	_floor_mesh.position = Vector3(
		ROOM.x * 0.5, -GROUND_2D_Y + 0.5, -floor_length * 0.5
	)
	generated.add_child(_floor_mesh)


func _make_floor_material() -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://scenes/world3d/floor.gdshader")
	material.set_shader_parameter(
		"albedo_texture",
		floor_texture if floor_texture != null else _make_noise_texture()
	)
	material.set_shader_parameter("tint", Vector3(floor_tint.r, floor_tint.g, floor_tint.b))
	material.set_shader_parameter("uv_scale", 1.0 / floor_texture_world_size)
	material.set_shader_parameter("fade_start", floor_fade_start)
	material.set_shader_parameter("fade_end", floor_fade_end)
	return material


func _make_noise_texture() -> Texture2D:
	var noise := FastNoiseLite.new()
	noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	noise.seed = noise_seed if noise_seed != 0 else randi()
	noise.frequency = noise_frequency
	noise.fractal_octaves = 4

	var texture := NoiseTexture2D.new()
	texture.width = 256
	texture.height = 256
	texture.seamless = true
	texture.noise = noise

	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0 - noise_gradient, 1.0 - noise_gradient, 1.0 - noise_gradient))
	ramp.set_color(1, Color(1.0, 1.0, 1.0))
	texture.color_ramp = ramp
	return texture


func _build_terrain() -> void:
	var layer := get_node_or_null(tilemap_path) as TileMapLayer
	if layer == null:
		push_warning("Pseudo3D: no TileMapLayer at %s" % tilemap_path)
		return

	var cells := layer.get_used_cells()
	if cells.is_empty():
		return

	var box := BoxMesh.new()
	box.size = Vector3(TILE, TILE, terrain_depth)

	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = box
	multimesh.instance_count = cells.size()

	var offset := layer.position
	for index in cells.size():
		var center_2d: Vector2 = offset + layer.map_to_local(cells[index])
		multimesh.set_instance_transform(
			index,
			Transform3D(Basis(), Vector3(center_2d.x, -center_2d.y, -terrain_depth * 0.5))
		)

	_terrain_mesh = MultiMeshInstance3D.new()
	_terrain_mesh.name = "Terrain"
	_terrain_mesh.multimesh = multimesh
	_terrain_mesh.material_override = _make_terrain_material()
	generated.add_child(_terrain_mesh)


func _make_terrain_material() -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = terrain_color
	material.roughness = terrain_roughness
	material.metallic = 0.0
	return material


func _setup_player_light() -> void:
	var level := get_parent()
	if level != null and level.has_node("Player"):
		_player = level.get_node("Player") as Node2D
	if not player_light_enabled or _player == null:
		return

	_player_light = OmniLight3D.new()
	_player_light.name = "PlayerLight"
	_player_light.light_color = player_light_color
	_player_light.light_energy = player_light_energy
	_player_light.omni_range = player_light_range
	_player_light.shadow_enabled = false
	_player_light.position = _to_3d(_player.global_position) + player_light_offset
	viewport.add_child(_player_light)


## Maps a 2D room coordinate (origin top-left, y down) to 3D world space.
func _to_3d(point: Vector2) -> Vector3:
	return Vector3(point.x, -point.y, 0.0)
