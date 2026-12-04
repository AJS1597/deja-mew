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
## Foot offset the Player uses to sit flush with the 2D floor line. The tilted
## orthographic floor projects a little higher than that line, so the cat is
## lifted by the difference to look like it stands on the floor, not the wall.
const PLAYER_GROUND_OFFSET := 4.0

@export var tilemap_path: NodePath = ^"../Solid"
## Turn the 3D backdrop off (2D only). Also switchable project-wide through the
## `pseudo_3d/enabled` project setting.
@export var enabled: bool = true
## The 3D backdrop is rendered at this multiple of the room size, then scaled
## back down to the room. Higher = crisper 3D at higher display resolutions,
## at more GPU cost.
@export_range(1.0, 6.0, 1.0) var render_scale: float = 4.0

@export_group("Camera")
@export var ortho_size: float = 288.0
@export var camera_pitch_degrees: float = 18.0
@export var camera_yaw_degrees: float = 0.0
@export var camera_distance: float = 420.0
@export var camera_x_shift: float = 0.0
@export var camera_y_shift: float = 0.0

@export_group("Terrain")
@export var terrain_depth: float = 34.0
## Diagonal extrusion per unit of depth, for a fake 3/4 look. The tiles' front
## faces stay aligned with the 2D art; only the extruded part leans.
## (0, 0) extrudes straight back; negative x leans the blocks up and to the left.
@export var terrain_skew: Vector2 = Vector2(0.0, 0.0)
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

@export_group("Fill Light")
@export var fill_light_enabled: bool = true
@export var fill_color: Color = Color(0.45, 0.62, 1.0, 1.0)
@export var fill_energy: float = 0.4
@export var fill_rotation_degrees: Vector3 = Vector3(-14.0, 152.0, 0.0)

@export_group("Particles")
@export var ambient_dust_enabled: bool = true
@export var ambient_dust_amount: int = 70
@export var dust_color: Color = Color(0.85, 0.90, 1.0, 0.4)
@export var event_particles_enabled: bool = true

@onready var display: Sprite2D = $ViewportDisplay
@onready var viewport: SubViewport = $SubViewport
@onready var camera: Camera3D = $SubViewport/Camera3D
@onready var generated: Node3D = $SubViewport/Generated

var _player: Node2D
var _player_light: OmniLight3D
var _floor_mesh: MeshInstance3D
var _terrain_mesh: MultiMeshInstance3D


func _ready() -> void:
	viewport.size = Vector2i(int(ROOM.x * render_scale), int(ROOM.y * render_scale))
	display.texture = viewport.get_texture()
	display.scale = Vector2.ONE / render_scale
	_configure_environment()
	_place_camera()
	_build_floor()
	_build_terrain()
	_find_player()
	_setup_player_light()
	_setup_fill_light()
	_setup_dust()
	_connect_player_signals()
	_apply_enabled()


## Enables or disables the 3D backdrop at runtime.
func set_enabled(value: bool) -> void:
	enabled = value
	_apply_enabled()


func _apply_enabled() -> void:
	var active := enabled and bool(ProjectSettings.get_setting("pseudo_3d/enabled", true))
	display.visible = active
	viewport.render_target_update_mode = (
		SubViewport.UPDATE_ALWAYS if active else SubViewport.UPDATE_DISABLED
	)
	_align_player_to_floor(active)


## Lifts the cat by however much the 3D floor projects above the 2D floor line,
## so its paws land on the floor instead of the extruded wall face. With the 3D
## off, the plain 2D foot offset is restored.
func _align_player_to_floor(active: bool) -> void:
	if not (_player is Player):
		return
	var offset := PLAYER_GROUND_OFFSET
	if active:
		var pitch := deg_to_rad(camera_pitch_degrees)
		offset -= (GROUND_2D_Y - ROOM.y * 0.5) * (1.0 - cos(pitch))
	(_player as Player).ground_offset_px = offset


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
	var yaw := deg_to_rad(camera_yaw_degrees)
	var target := Vector3(ROOM.x * 0.5, -ROOM.y * 0.5, 0.0)
	var direction := Vector3(
		-cos(pitch) * sin(yaw),
		-sin(pitch),
		-cos(pitch) * cos(yaw)
	)
	var position := target - direction * camera_distance
	position.x += camera_x_shift
	position.y += camera_y_shift

	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.size = ortho_size
	camera.position = position
	camera.look_at(target, Vector3.UP)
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

	# Greedy-merge the tiles into rectangles so the extruded slabs are solid
	# blocks instead of one leaning box per tile (which sawtooths on walls).
	var used: Dictionary = {}
	for cell in cells:
		used[cell] = true
	var visited: Dictionary = {}
	var rects: Array[Rect2i] = []
	var ordered := cells.duplicate()
	ordered.sort_custom(func(a: Vector2i, b: Vector2i) -> bool:
		return a.y < b.y or (a.y == b.y and a.x < b.x)
	)
	for cell in ordered:
		if visited.has(cell):
			continue
		var width := 1
		while used.has(Vector2i(cell.x + width, cell.y)) and not visited.has(Vector2i(cell.x + width, cell.y)):
			width += 1
		var height := 1
		while true:
			var full := true
			for dx in width:
				if not used.has(Vector2i(cell.x + dx, cell.y + height)):
					full = false
					break
			if not full:
				break
			height += 1
		for dy in height:
			for dx in width:
				visited[Vector2i(cell.x + dx, cell.y + dy)] = true
		rects.append(Rect2i(cell.x, cell.y, width, height))

	# Unit cube; the per-instance basis scales it to each rect and shears it.
	var box := BoxMesh.new()
	box.size = Vector3.ONE

	var multimesh := MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.mesh = box
	multimesh.instance_count = rects.size()

	# Shear the extrusion so the blocks lean up and sideways (fake 3/4) while
	# their front faces stay axis-aligned with the 2D tile art.
	var direction := Vector3(terrain_skew.x, terrain_skew.y, -1.0).normalized()
	var offset := layer.position

	for index in rects.size():
		var rect: Rect2i = rects[index]
		var top_left: Vector2 = offset + layer.map_to_local(rect.position)
		var bottom_right: Vector2 = offset + layer.map_to_local(
			rect.position + rect.size - Vector2i.ONE
		)
		var center := (top_left + bottom_right) * 0.5
		var front := Vector3(center.x, -center.y, 0.0)

		var basis := Basis()
		basis.x = Vector3(rect.size.x * TILE, 0.0, 0.0)
		basis.y = Vector3(0.0, rect.size.y * TILE, 0.0)
		basis.z = direction * terrain_depth
		multimesh.set_instance_transform(
			index,
			Transform3D(basis, front + direction * (terrain_depth * 0.5))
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


func _find_player() -> void:
	var level := get_parent()
	if level != null and level.has_node("Player"):
		_player = level.get_node("Player") as Node2D


func _setup_player_light() -> void:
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


func _setup_fill_light() -> void:
	if not fill_light_enabled:
		return

	var fill := DirectionalLight3D.new()
	fill.name = "FillLight"
	fill.light_color = fill_color
	fill.light_energy = fill_energy
	fill.rotation_degrees = fill_rotation_degrees
	fill.shadow_enabled = false
	viewport.add_child(fill)


func _setup_dust() -> void:
	if not ambient_dust_enabled:
		return

	var dust := _make_particles(dust_color, ambient_dust_amount)
	dust.name = "AmbientDust"
	dust.lifetime = 8.0
	dust.preprocess = 8.0
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(ROOM.x * 0.6, ROOM.y * 0.6, 90.0)
	dust.direction = Vector3(0.0, 1.0, 0.0)
	dust.spread = 180.0
	dust.initial_velocity_min = 1.0
	dust.initial_velocity_max = 6.0
	dust.gravity = Vector3(1.0, 3.0, 0.0)
	dust.scale_amount_min = 0.5
	dust.scale_amount_max = 1.4
	dust.position = Vector3(ROOM.x * 0.5, -ROOM.y * 0.5, 20.0)
	viewport.add_child(dust)


func _connect_player_signals() -> void:
	var player := _player as Player
	if player == null:
		return
	if not player.landed.is_connected(_on_player_landed):
		player.landed.connect(_on_player_landed)
	if not player.dashed.is_connected(_on_player_dashed):
		player.dashed.connect(_on_player_dashed)


func _on_player_landed() -> void:
	if not event_particles_enabled or _player == null:
		return
	_spawn_burst(
		_to_3d(_player.global_position) + Vector3(0.0, -8.0, 12.0),
		Vector3.UP,
		Color(0.78, 0.82, 0.9, 0.55),
		14,
		45.0,
		0.5
	)


func _on_player_dashed(direction: Vector2) -> void:
	if not event_particles_enabled or _player == null:
		return
	var trail := -_to_3d(direction).normalized()
	_spawn_burst(
		_to_3d(_player.global_position) + Vector3(0.0, -8.0, 14.0),
		trail,
		Color(0.6, 0.85, 1.0, 0.7),
		16,
		95.0,
		0.35
	)


func _spawn_burst(
	position: Vector3,
	direction: Vector3,
	color: Color,
	amount: int,
	speed: float,
	life: float
) -> void:
	var particles := _make_particles(color, amount)
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.lifetime = life
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINT
	particles.direction = direction if direction.length() > 0.01 else Vector3.UP
	particles.spread = 65.0
	particles.initial_velocity_min = speed * 0.35
	particles.initial_velocity_max = speed
	particles.gravity = Vector3(0.0, -150.0, 0.0)
	particles.scale_amount_min = 0.6
	particles.scale_amount_max = 1.4
	particles.position = position
	viewport.add_child(particles)
	particles.emitting = true
	get_tree().create_timer(life + 0.3).timeout.connect(particles.queue_free)


func _make_particles(color: Color, amount: int) -> CPUParticles3D:
	var particles := CPUParticles3D.new()
	particles.amount = maxi(amount, 1)
	particles.color = color
	particles.mesh = _make_particle_quad()

	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	material.vertex_color_use_as_albedo = true
	material.albedo_color = Color.WHITE
	particles.material_override = material
	return particles


func _make_particle_quad() -> QuadMesh:
	var quad := QuadMesh.new()
	quad.size = Vector2(2.5, 2.5)
	return quad


## Maps a 2D room coordinate (origin top-left, y down) to 3D world space.
func _to_3d(point: Vector2) -> Vector3:
	return Vector3(point.x, -point.y, 0.0)
