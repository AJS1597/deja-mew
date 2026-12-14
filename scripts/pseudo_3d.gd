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
@export var camera_pitch_degrees: float = 12.0
@export var camera_yaw_degrees: float = -10.0
## 0 = auto (frame the room). Positive values override the perspective field of view.
@export var camera_zoom_out: float = 1.08
@export var camera_fov_degrees: float = 0.0
@export var camera_distance: float = 420.0
@export var camera_x_shift: float = 0.0
@export var camera_y_shift: float = 0.0

@export_group("Terrain")
@export var terrain_depth: float = 34.0
## Hide the 2D TileMapLayer's rendering while the textured 3D terrain is shown
## (collision is unaffected) so the 3D mesh is the visible level.
@export var hide_2d_tiles: bool = true
@export var terrain_color: Color = Color(0.86, 0.88, 0.86, 1.0)
@export var terrain_roughness: float = 0.9
## High-res atlas used for the front (player-facing) tile faces.
@export var terrain_atlas: Texture2D = preload("res://assets/tiles/grass/tile_atlas.jpg")
@export var atlas_grid: Vector2i = Vector2i(3, 3)
## Grass texture drawn on the floor, ceiling and inner walls (the surfaces the
## player touches / wallslides on). This is the pure grass texture.
@export var top_texture: Texture2D = preload("res://assets/tiles/grass/top_texture.jpg")
## How many tiles one repeat of the grass texture spans (larger = more zoomed in).
@export var top_texture_uv_scale: float = 0.25

@export_group("Floor")
## The big ground plane. Off by default now; a scrolling cloud background is
## planned instead.
@export var floor_enabled: bool = false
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

@export_group("Backdrop")
## A plane behind the level, parallel to the play plane, so it stays the level's
## "back wall" at every camera angle. Shows the background image.
@export var backdrop_enabled: bool = true
@export var background_texture: Texture2D = preload("res://assets/background/background.jpg")
## When the level number N has its own art
## (`assets/background/sky_<N>.jpg` / `Clouds_<N>.png`) use it; otherwise fall
## back to the textures above (level 1's sky), so levels without custom art
## reuse background 1.
@export var per_level_background: bool = true
## How much larger than the room the back wall is, so it still covers the view
## when the camera is yawed.
@export var backdrop_scale: float = 1.0
@export var backdrop_color: Color = Color(1.0, 1.0, 1.0, 1.0)
## Distance behind the terrain's back faces.
@export var backdrop_depth_margin: float = 60.0

@export_group("Clouds")
## A second plane in front of the back wall that scrolls slowly.
@export var cloud_texture: Texture2D = preload("res://assets/background/clouds.png")
@export var cloud_repeats: float = 1.0
## Texture offsets per second (higher = faster).
@export var cloud_scroll_speed: float = 0.02
## How far in front of the back wall the clouds sit.
@export var cloud_depth_offset: float = 12.0

@export_group("Environment")
@export var ambient_color: Color = Color(0.38, 0.42, 0.55, 1.0)
@export var ambient_energy: float = 0.7
@export var sun_color: Color = Color(1.0, 0.96, 0.88, 1.0)
@export var sun_energy: float = 0.85
@export var sun_rotation_degrees: Vector3 = Vector3(-52.0, -38.0, 0.0)
@export var sun_shadows: bool = false
@export var fog_enabled: bool = false
@export var fog_color: Color = Color(0.10, 0.12, 0.17, 1.0)
@export var fog_density: float = 0.0011
@export var glow_enabled: bool = true
@export var glow_intensity: float = 0.55

@export_group("Time of Day")
## When on, the sun/ambient/fill lights and the grass tint follow a
## day -> sunset -> midnight ramp keyed to the level number, so the tiles pick
## up the mood of the level's sky.
@export var per_level_lighting: bool = true
## How strongly the ramp tints the grass. 0 keeps the tiles untinted, 1 is full.
@export_range(0.0, 1.0, 0.05) var lighting_tint_strength: float = 1.0

@export_group("Player Light")
@export var player_light_enabled: bool = true
@export var player_light_color: Color = Color(1.0, 0.86, 0.62, 1.0)
@export var player_light_energy: float = 2.4
@export var player_light_range: float = 260.0
@export var player_light_offset: Vector3 = Vector3(0.0, -10.0, 26.0)

@export_group("Fill Light")
@export var fill_light_enabled: bool = true
@export var fill_color: Color = Color(0.45, 0.62, 1.0, 1.0)
@export var fill_energy: float = 0.3
@export var fill_rotation_degrees: Vector3 = Vector3(-14.0, 152.0, 0.0)

@export_group("Particles")
@export var ambient_dust_enabled: bool = false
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
var _tilemap: TileMapLayer
var _entities: Node3D
var _mirrors: Dictionary = {}
var _cloud_material: StandardMaterial3D
var _camera_actual_distance: float = 420.0
var _camera_position: Vector3 = Vector3.ZERO
var _camera_forward: Vector3 = Vector3(0.0, 0.0, -1.0)
## Cache of white silhouette textures (RGB forced white, alpha kept) for outlines.
var _white_cache: Dictionary = {}

## How far in front of the play plane 2D visuals are placed in 3D, so they draw
## over the terrain without z-fighting while still being depth-tested and fogged.
const ENTITY_Z := 0.5

## Paper Mario style outline: white copies stamped in a ring around each object.
const OUTLINE_COLOR := Color(1.0, 1.0, 1.0, 1.0)
const OUTLINE_SPRITE_DIST := 7.0
const OUTLINE_MESH_DIST := 2.0
const OUTLINE_DIRS := [
	Vector2(1.0, 0.0), Vector2(-1.0, 0.0), Vector2(0.0, 1.0), Vector2(0.0, -1.0),
	Vector2(0.7071, 0.7071), Vector2(-0.7071, 0.7071),
	Vector2(0.7071, -0.7071), Vector2(-0.7071, -0.7071),
]

## Transparent render order (higher draws later / on top): clouds, then the
## stamped entity outlines, then the entity sprites themselves.
const CLOUD_RENDER_PRIORITY := -2
const OUTLINE_RENDER_PRIORITY := -1

## Lighting keyframes for the day -> sunset -> midnight ramp (level 1 -> level 9).
## `tint` multiplies the terrain albedo; the rest drive the 3D lights.
const LIGHT_DAY := {
	"tint": Color(0.90, 0.96, 1.0),
	"sun": Color(1.0, 0.97, 0.90),
	"sun_energy": 0.85,
	"ambient": Color(0.52, 0.63, 0.82),
	"ambient_energy": 0.65,
	"fill": Color(0.45, 0.62, 1.0),
	"fill_energy": 0.30,
}
const LIGHT_SUNSET := {
	"tint": Color(1.0, 0.79, 0.60),
	"sun": Color(1.0, 0.70, 0.46),
	"sun_energy": 0.92,
	"ambient": Color(0.86, 0.60, 0.50),
	"ambient_energy": 0.62,
	"fill": Color(0.74, 0.52, 0.56),
	"fill_energy": 0.30,
}
const LIGHT_MIDNIGHT := {
	"tint": Color(0.52, 0.60, 0.86),
	"sun": Color(0.70, 0.80, 1.0),
	"sun_energy": 0.60,
	"ambient": Color(0.44, 0.50, 0.70),
	"ambient_energy": 0.78,
	"fill": Color(0.42, 0.52, 0.82),
	"fill_energy": 0.34,
}


func _ready() -> void:
	_tilemap = get_node_or_null(tilemap_path) as TileMapLayer
	viewport.size = Vector2i(int(ROOM.x * render_scale), int(ROOM.y * render_scale))
	viewport.transparent_bg = false
	display.texture = viewport.get_texture()
	display.scale = Vector2.ONE / render_scale
	_resolve_lighting()
	_configure_environment()
	_resolve_background()
	_place_camera()
	_build_backdrop()
	_build_floor()
	_build_terrain()
	_entities = Node3D.new()
	_entities.name = "Entities"
	viewport.add_child(_entities)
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
	if _tilemap == null:
		_tilemap = get_node_or_null(tilemap_path) as TileMapLayer
	if _tilemap != null:
		_tilemap.visible = not (active and hide_2d_tiles)
	_align_player_to_floor(active)
	if not active:
		_release_mirrors()


## Mirrors the level's flat 2D visuals (the player, ghosts and the polygon
## objects) into the 3D scene as sprites/quads so the whole diorama shares one
## camera, then hides the 2D originals. Collision and logic are untouched.
func _sync_entities() -> void:
	if _entities == null or not display.visible:
		return
	var level := get_parent()
	if level == null:
		return

	var visuals: Array[Node2D] = []
	_collect_visuals(level, visuals)

	for source in _mirrors.keys():
		if not is_instance_valid(source) or not visuals.has(source):
			(_mirrors[source] as Node3D).queue_free()
			_mirrors.erase(source)

	for visual in visuals:
		if not _mirrors.has(visual):
			_mirrors[visual] = _make_mirror(visual)
			visual.visible = false
		_update_mirror(visual, _mirrors[visual])


func _collect_visuals(node: Node, out: Array[Node2D]) -> void:
	# Never mirror Pseudo3D's own nodes (its ViewportDisplay is a Sprite2D).
	if node == self:
		return
	if node is AnimatedSprite2D or node is Sprite2D or node is Polygon2D \
			or (node is TileMapLayer and node != _tilemap):
		out.append(node)
		return
	for child in node.get_children():
		if child is SubViewport:
			continue
		_collect_visuals(child, out)


func _make_mirror(visual: Node2D) -> Node3D:
	if visual is TileMapLayer:
		return _build_tile_mirror(visual)

	if visual is AnimatedSprite2D or visual is Sprite2D:
		var sprite := Sprite3D.new()
		sprite.pixel_size = 1.0
		sprite.shaded = false
		# Hand-drawn sprite art (door/button) reads better smooth; the cat frames
		# stay nearest to match their look.
		sprite.texture_filter = (
			BaseMaterial3D.TEXTURE_FILTER_NEAREST if visual is AnimatedSprite2D
			else BaseMaterial3D.TEXTURE_FILTER_LINEAR
		)
		sprite.add_child(_make_sprite_outline())
		_entities.add_child(sprite)
		return sprite

	var polygon := visual as Polygon2D
	var mesh := MeshInstance3D.new()
	var material := StandardMaterial3D.new()
	material.albedo_color = polygon.color
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mesh.material_override = material
	mesh.mesh = _polygon_mesh(polygon.polygon)
	mesh.add_child(_make_mesh_outline(mesh.mesh))
	_entities.add_child(mesh)
	return mesh


## Builds a 3D mirror of a TileMapLayer (a moving platform's painted tiles) by
## extruding it into boxes exactly like the level terrain, grouped per tile type
## so each type's front face shows its atlas art. The mesh is local to the layer;
## `_update_mirror` places it at the layer's moving position every frame.
func _build_tile_mirror(layer: TileMapLayer) -> Node3D:
	var holder := Node3D.new()
	holder.name = "TileMirror"

	var tile_set := layer.tile_set
	var tile_size := Vector2(tile_set.tile_size) if tile_set != null else Vector2(TILE, TILE)

	# A tileset tagged `_flat` (the spike tileset) is drawn as upright quads the
	# way the old hazard polygon was, instead of extruded boxes.
	if tile_set != null and tile_set.has_meta("_flat"):
		holder.set_meta("_flat", true)
		_build_flat_tiles(holder, layer, tile_size)
		_entities.add_child(holder)
		return holder

	var groups: Dictionary = {}
	for cell in layer.get_used_cells():
		var source_id := layer.get_cell_source_id(cell)
		if source_id < 0:
			continue
		var coords := layer.get_cell_atlas_coords(cell)
		var key := Vector3i(source_id, coords.x, coords.y)
		if not groups.has(key):
			groups[key] = []
		groups[key].append(cell)

	for key in groups:
		var rects := _merge_rects(groups[key])
		if rects.is_empty():
			continue
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for rect in rects:
			_add_rect_box(st, rect, tile_size)
		var instance := MeshInstance3D.new()
		instance.mesh = st.commit()
		instance.material_override = _make_tile_material(layer, key)
		holder.add_child(instance)

	_entities.add_child(holder)
	return holder


## One upright textured quad per tile, for flat tiles like spikes.
func _build_flat_tiles(holder: Node3D, layer: TileMapLayer, tile_size: Vector2) -> void:
	var source := layer.tile_set.get_source(0) as TileSetAtlasSource
	# A tileset may point at a hi-res texture for these quads (the 16px grid tile
	# is too low-res for smooth art and aliases badly when scaled up).
	var texture: Texture2D = null
	if layer.tile_set.has_meta("_flat_texture"):
		var hd = layer.tile_set.get_meta("_flat_texture")
		if hd is Texture2D:
			texture = hd
	if texture == null and source != null:
		texture = source.texture

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cell in layer.get_used_cells():
		var x0 := cell.x * tile_size.x
		var x1 := x0 + tile_size.x
		var y0 := -cell.y * tile_size.y
		var y1 := y0 - tile_size.y
		# Honour the tile's flip/rotate flags (packed into the alternative id) so
		# spikes keep the orientation they were placed with.
		var alt := layer.get_cell_alternative_tile(cell)
		var flip_h := (alt & 4096) != 0
		var flip_v := (alt & 8192) != 0
		var transpose := (alt & 16384) != 0
		_add_quad(st, Vector3(x0, y1, 0.0), Vector3(x0, y0, 0.0),
			Vector3(x1, y0, 0.0), Vector3(x1, y1, 0.0), Vector3(0, 0, 1),
			_tile_uv(Vector2(0, 1), flip_h, flip_v, transpose),
			_tile_uv(Vector2(0, 0), flip_h, flip_v, transpose),
			_tile_uv(Vector2(1, 0), flip_h, flip_v, transpose),
			_tile_uv(Vector2(1, 1), flip_h, flip_v, transpose))

	var instance := MeshInstance3D.new()
	instance.name = "FlatTiles"
	instance.mesh = st.commit()
	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_texture = texture
	material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	instance.material_override = material
	holder.add_child(instance)


## Applies a tile cell's flip/transpose flags to a UV corner, matching how the
## TileMapLayer draws the tile. When transposed, the flips act on the swapped
## axes (flip_h on v, flip_v on u) so horizontal spikes point the same way as in
## the 2D tilemap.
func _tile_uv(uv: Vector2, flip_h: bool, flip_v: bool, transpose: bool) -> Vector2:
	var u := uv.x
	var v := uv.y
	if transpose:
		var nu := 1.0 - v
		var nv := u
		if flip_h:
			nv = 1.0 - nv
		if flip_v:
			nu = 1.0 - nu
		return Vector2(nu, nv)
	if flip_h:
		u = 1.0 - u
	if flip_v:
		v = 1.0 - v
	return Vector2(u, v)


## A slightly larger, dark copy of a sprite sitting just behind it. It uses the
## Stamps several dark copies of the sprite in a ring around it. Offsetting (not
## scaling) gives a uniform-thickness Paper Mario outline.
## A solid-white version of a sprite texture (RGB white, alpha preserved) used
## for the outline copies so the outline is white regardless of the art colour.
func _white_texture(texture: Texture2D) -> Texture2D:
	if texture == null:
		return null
	if _white_cache.has(texture):
		return _white_cache[texture]
	var image := texture.get_image()
	if image == null:
		return texture
	image = image.duplicate()
	image.convert(Image.FORMAT_RGBA8)
	for y in image.get_height():
		for x in image.get_width():
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, image.get_pixel(x, y).a))
	var white := ImageTexture.create_from_image(image)
	_white_cache[texture] = white
	return white


func _make_sprite_outline() -> Node3D:
	var holder := Node3D.new()
	holder.name = "Outline"
	for dir in OUTLINE_DIRS:
		var copy := Sprite3D.new()
		copy.pixel_size = 1.0
		copy.shaded = false
		copy.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		copy.modulate = OUTLINE_COLOR
		copy.render_priority = OUTLINE_RENDER_PRIORITY
		copy.position = Vector3(dir.x * OUTLINE_SPRITE_DIST, dir.y * OUTLINE_SPRITE_DIST, -0.3)
		holder.add_child(copy)
	return holder


func _make_mesh_outline(source: Mesh) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Outline"
	var material := StandardMaterial3D.new()
	material.albedo_color = OUTLINE_COLOR
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for dir in OUTLINE_DIRS:
		var copy := MeshInstance3D.new()
		copy.mesh = source
		copy.material_override = material
		copy.position = Vector3(dir.x * OUTLINE_MESH_DIST, dir.y * OUTLINE_MESH_DIST, -0.3)
		holder.add_child(copy)
	return holder


func _update_mirror(visual: Node2D, mirror: Node3D) -> void:
	if visual is TileMapLayer:
		# A platform's extruded tiles sit at the play plane (z = 0), like terrain;
		# flat tiles (spikes) sit at the entity plane so terrain does not hide them.
		var layer_transform := visual.global_transform
		var layer_basis := Basis()
		layer_basis.x = Vector3(layer_transform.x.x, -layer_transform.x.y, 0.0)
		layer_basis.y = Vector3(-layer_transform.y.x, layer_transform.y.y, 0.0)
		layer_basis.z = Vector3(0.0, 0.0, 1.0)
		var layer_z := ENTITY_Z if mirror.has_meta("_flat") else 0.0
		mirror.transform = Transform3D(layer_basis, Vector3(
			layer_transform.origin.x, -layer_transform.origin.y, layer_z
		))
		return

	var gt := visual.global_transform
	var flip := 1.0
	if visual is AnimatedSprite2D and (visual as AnimatedSprite2D).flip_h:
		flip = -1.0
	elif visual is Sprite2D and (visual as Sprite2D).flip_h:
		flip = -1.0

	var basis := Basis()
	basis.x = Vector3(gt.x.x, -gt.x.y, 0.0) * flip
	basis.y = Vector3(-gt.y.x, gt.y.y, 0.0)
	basis.z = Vector3(0.0, 0.0, 1.0)
	mirror.transform = Transform3D(basis, Vector3(gt.origin.x, -gt.origin.y, ENTITY_Z))

	if visual is Sprite2D and not (visual is AnimatedSprite2D):
		var static_sprite := visual as Sprite2D
		var sprite3d := mirror as Sprite3D
		sprite3d.texture = static_sprite.texture
		sprite3d.modulate = static_sprite.modulate
		var static_outline := mirror.get_node_or_null("Outline")
		if static_outline != null:
			for copy in static_outline.get_children():
				(copy as Sprite3D).texture = _white_texture(static_sprite.texture)

	if visual is AnimatedSprite2D:
		var animated := visual as AnimatedSprite2D
		if animated.sprite_frames != null:
			var texture := animated.sprite_frames.get_frame_texture(
				animated.animation, animated.frame
			)
			var sprite := mirror as Sprite3D
			sprite.texture = texture
			sprite.modulate = animated.modulate
			var outline := mirror.get_node_or_null("Outline")
			if outline != null:
				for copy in outline.get_children():
					(copy as Sprite3D).texture = _white_texture(texture)


func _polygon_mesh(polygon: PackedVector2Array) -> Mesh:
	var indices := Geometry2D.triangulate_polygon(polygon)
	if indices.is_empty() or polygon.is_empty():
		return null
	var vertices := PackedVector3Array()
	var normals := PackedVector3Array()
	for point in polygon:
		vertices.append(Vector3(point.x, -point.y, 0.0))
		normals.append(Vector3(0.0, 0.0, 1.0))
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


func _release_mirrors() -> void:
	for source in _mirrors.keys():
		if is_instance_valid(source):
			(source as CanvasItem).visible = true
		if is_instance_valid(_mirrors[source]):
			(_mirrors[source] as Node).queue_free()
	_mirrors.clear()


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


func _process(delta: float) -> void:
	if _player_light != null and _player != null and is_instance_valid(_player):
		_player_light.position = _to_3d(_player.global_position) + player_light_offset
	if _cloud_material != null:
		_cloud_material.uv1_offset.x = fposmod(
			_cloud_material.uv1_offset.x - cloud_scroll_speed * delta, 1.0
		)
	_sync_entities()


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
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.0, 0.0, 0.0, 1.0)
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
	# Pull the camera back for the zoom-out while the FOV keeps framing the room
	# from the nominal distance, so the view widens without extra distortion.
	var distance := camera_distance * camera_zoom_out
	_camera_actual_distance = distance
	var position := target - direction * distance
	position.x += camera_x_shift
	position.y += camera_y_shift
	_camera_position = position
	_camera_forward = direction

	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	# Auto FOV frames the room; a positive camera_fov_degrees overrides it.
	if camera_fov_degrees > 0.0:
		camera.fov = camera_fov_degrees
	else:
		camera.fov = rad_to_deg(2.0 * atan((ROOM.y * 0.5) / camera_distance))
	camera.position = position
	camera.look_at(target, Vector3.UP)
	camera.near = 1.0
	camera.far = distance + floor_length + 3000.0




func _build_floor() -> void:
	if not floor_enabled:
		return
	var plane := PlaneMesh.new()
	plane.size = Vector2(floor_half_width * 2.0, floor_length)

	_floor_mesh = MeshInstance3D.new()
	_floor_mesh.name = "Floor"
	_floor_mesh.mesh = plane
	_floor_mesh.material_override = _make_floor_material()
	_floor_mesh.position = Vector3(
		ROOM.x * 0.5, -GROUND_2D_Y - 1.5, -floor_length * 0.5
	)
	generated.add_child(_floor_mesh)


## Applies the level's time-of-day lighting before the environment and terrain
## are built, so the sun/ambient/fill colours and the grass tint match the sky.
func _resolve_lighting() -> void:
	if not per_level_lighting:
		return
	var level := get_parent()
	var number := 1
	var count := 9
	if level != null:
		if level.get("level_number") != null:
			number = int(level.get("level_number"))
		if level.get("level_count") != null:
			count = maxi(int(level.get("level_count")), 2)
	var t := clampf(float(number - 1) / float(count - 1), 0.0, 1.0)
	var preset := _sample_lighting(t)
	sun_color = preset["sun"] as Color
	sun_energy = float(preset["sun_energy"])
	ambient_color = preset["ambient"] as Color
	ambient_energy = float(preset["ambient_energy"])
	fill_color = preset["fill"] as Color
	fill_energy = float(preset["fill_energy"])
	terrain_color = Color(1.0, 1.0, 1.0).lerp(preset["tint"] as Color, lighting_tint_strength)


## Blends the day/sunset/midnight keyframes for a normalised time [param t]
## (0 = level 1, 1 = the last level), with sunset at the midpoint.
func _sample_lighting(t: float) -> Dictionary:
	if t <= 0.5:
		return _blend_lighting(LIGHT_DAY, LIGHT_SUNSET, t * 2.0)
	return _blend_lighting(LIGHT_SUNSET, LIGHT_MIDNIGHT, (t - 0.5) * 2.0)


func _blend_lighting(a: Dictionary, b: Dictionary, w: float) -> Dictionary:
	return {
		"tint": (a["tint"] as Color).lerp(b["tint"], w),
		"sun": (a["sun"] as Color).lerp(b["sun"], w),
		"sun_energy": lerpf(a["sun_energy"], b["sun_energy"], w),
		"ambient": (a["ambient"] as Color).lerp(b["ambient"], w),
		"ambient_energy": lerpf(a["ambient_energy"], b["ambient_energy"], w),
		"fill": (a["fill"] as Color).lerp(b["fill"], w),
		"fill_energy": lerpf(a["fill_energy"], b["fill_energy"], w),
	}


## Picks this level's sky and cloud art from the level number when it exists.
## A level with its own `sky_<n>.jpg` uses it, and uses `Clouds_<n>.png` if that
## exists or no clouds at all if it does not (e.g. level 9 is sky only). Levels
## without custom art (level 1) keep the exported textures.
func _resolve_background() -> void:
	if not per_level_background:
		return
	var level := get_parent()
	var number := 1
	if level != null and level.get("level_number") != null:
		number = int(level.get("level_number"))
	var sky_path := "res://assets/background/sky_%d.jpg" % number
	if not ResourceLoader.exists(sky_path):
		return
	background_texture = load(sky_path)
	var cloud_path := "res://assets/background/Clouds_%d.png" % number
	cloud_texture = load(cloud_path) if ResourceLoader.exists(cloud_path) else null


func _build_backdrop() -> void:
	if not backdrop_enabled:
		return

	# The back wall is the level's rectangle projected along the camera's view
	# rays to a far distance, so it lines up with the level's outline exactly at
	# this (fixed) camera angle and never spills past it.
	var depth := terrain_depth + backdrop_depth_margin
	var distance := _camera_actual_distance + depth

	var material := StandardMaterial3D.new()
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	material.albedo_color = backdrop_color
	material.cull_mode = BaseMaterial3D.CULL_DISABLED
	if background_texture != null:
		material.albedo_texture = background_texture
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR

	var backdrop := MeshInstance3D.new()
	backdrop.name = "Backdrop"
	backdrop.mesh = _projected_quad(distance)
	backdrop.material_override = material
	generated.add_child(backdrop)

	if cloud_texture == null:
		return

	var cloud_material := StandardMaterial3D.new()
	cloud_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cloud_material.albedo_texture = cloud_texture
	cloud_material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR
	cloud_material.texture_repeat = true
	# The cloud art has an alpha channel; without alpha blending the transparent
	# areas render opaque and hide the sky behind them.
	cloud_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cloud_material.cull_mode = BaseMaterial3D.CULL_DISABLED
	cloud_material.uv1_scale = Vector3(maxf(cloud_repeats, 0.01), 1.0, 1.0)
	# Transparent objects are sorted by render priority, not depth, so the entity
	# sprites (and their outlines) sort over the clouds only if the clouds draw
	# first. Push the clouds to the back of the transparent queue.
	cloud_material.render_priority = CLOUD_RENDER_PRIORITY

	var clouds := MeshInstance3D.new()
	clouds.name = "Clouds"
	clouds.mesh = _projected_quad(distance - cloud_depth_offset)
	clouds.material_override = cloud_material
	generated.add_child(clouds)
	_cloud_material = cloud_material


## Quad whose corners are the level's rectangle projected along the camera rays
## onto a plane a constant [param distance] in front of the camera (measured
## along the view axis). Because each corner lies on the same ray as the level's
## matching corner, it projects onto exactly the same screen position; because
## the plane is camera-facing and at one depth, it never dips in front of the
## terrain (a constant Euclidean distance would bow the quad toward the camera).
func _projected_quad(distance: float) -> ArrayMesh:
	var centre := Vector3(ROOM.x * 0.5, -ROOM.y * 0.5, 0.0)
	var half := Vector2(ROOM.x, ROOM.y) * 0.5 * backdrop_scale
	var corners: Array[Vector3] = [
		centre + Vector3(-half.x, half.y, 0.0),
		centre + Vector3(half.x, half.y, 0.0),
		centre + Vector3(half.x, -half.y, 0.0),
		centre + Vector3(-half.x, -half.y, 0.0),
	]

	var forward := _camera_forward
	var vertices := PackedVector3Array()
	for corner in corners:
		var ray: Vector3 = (corner - _camera_position).normalized()
		var along := maxf(ray.dot(forward), 0.001)
		vertices.append(_camera_position + ray * (distance / along))

	var normals := PackedVector3Array()
	for vertex in vertices:
		normals.append(-forward)

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([
		Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)
	])
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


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

	var tile_set := layer.tile_set
	var tile_size := Vector2(tile_set.tile_size) if tile_set != null else Vector2(TILE, TILE)

	# Group cells by tile type so each type's front faces can show its atlas art
	# (the other faces all use the grass top texture).
	var groups: Dictionary = {}
	for cell in cells:
		var source_id := layer.get_cell_source_id(cell)
		if source_id < 0:
			continue
		var coords := layer.get_cell_atlas_coords(cell)
		var key := Vector3i(source_id, coords.x, coords.y)
		if not groups.has(key):
			groups[key] = []
		groups[key].append(cell)

	for key in groups:
		_build_tile_group(layer, key, groups[key], tile_size)


## Builds one textured mesh for a single tile type, greedy-merged into boxes.
func _build_tile_group(layer: TileMapLayer, key: Vector3i, cells: Array, tile_size: Vector2) -> void:
	var rects := _merge_rects(cells)
	if rects.is_empty():
		return

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for rect in rects:
		_add_rect_box(st, rect, tile_size)

	var instance := MeshInstance3D.new()
	instance.name = "Terrain_%d_%d_%d" % [key.x, key.y, key.z]
	instance.mesh = st.commit()
	instance.material_override = _make_tile_material(layer, key)
	generated.add_child(instance)


## Greedy-merges cells into as few rectangles as possible.
func _merge_rects(cells: Array) -> Array[Rect2i]:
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
	return rects


## Adds a textured box for one merged rectangle. X/Y stay aligned with the 2D
## room (1 unit = 1 px); the box extrudes straight back by terrain_depth.
## Every face is wound clockwise as seen from outside, so no face is culled or
## gets its normal flipped by Godot.
func _add_rect_box(st: SurfaceTool, rect: Rect2i, tile_size: Vector2) -> void:
	var x0 := rect.position.x * tile_size.x
	var x1 := (rect.position.x + rect.size.x) * tile_size.x
	var top := -rect.position.y * tile_size.y
	var bottom := -(rect.position.y + rect.size.y) * tile_size.y
	var front := 0.0
	var back := -terrain_depth

	var w := float(rect.size.x)
	var h := float(rect.size.y)
	var d := terrain_depth / tile_size.y

	# front (+Z) - one quad per tile, UVs 0..1, so filtering doesn't bleed across
	# the atlas region at the tile boundaries (which showed as seams).
	for ty in rect.size.y:
		for tx in rect.size.x:
			var fx0 := (rect.position.x + tx) * tile_size.x
			var fx1 := fx0 + tile_size.x
			var fy0 := -(rect.position.y + ty) * tile_size.y
			var fy1 := fy0 - tile_size.y
			_add_quad(st, Vector3(fx0, fy1, front), Vector3(fx0, fy0, front),
				Vector3(fx1, fy0, front), Vector3(fx1, fy1, front), Vector3(0, 0, 1),
				Vector2(0, 1), Vector2(0, 0), Vector2(1, 0), Vector2(1, 1))
	# back (-Z)
	_add_quad(st, Vector3(x1, bottom, back), Vector3(x1, top, back),
		Vector3(x0, top, back), Vector3(x0, bottom, back), Vector3(0, 0, -1),
		Vector2(0, h), Vector2(0, 0), Vector2(w, 0), Vector2(w, h))
	# top (+Y)
	_add_quad(st, Vector3(x0, top, back), Vector3(x1, top, back),
		Vector3(x1, top, front), Vector3(x0, top, front), Vector3(0, 1, 0),
		Vector2(0, 0), Vector2(w, 0), Vector2(w, d), Vector2(0, d))
	# bottom (-Y)
	_add_quad(st, Vector3(x0, bottom, front), Vector3(x1, bottom, front),
		Vector3(x1, bottom, back), Vector3(x0, bottom, back), Vector3(0, -1, 0),
		Vector2(0, h), Vector2(w, h), Vector2(w, 0), Vector2(0, 0))
	# left (-X)
	_add_quad(st, Vector3(x0, bottom, front), Vector3(x0, bottom, back),
		Vector3(x0, top, back), Vector3(x0, top, front), Vector3(-1, 0, 0),
		Vector2(0, h), Vector2(d, h), Vector2(d, 0), Vector2(0, 0))
	# right (+X)
	_add_quad(st, Vector3(x1, bottom, back), Vector3(x1, bottom, front),
		Vector3(x1, top, front), Vector3(x1, top, back), Vector3(1, 0, 0),
		Vector2(0, h), Vector2(d, h), Vector2(d, 0), Vector2(0, 0))


func _add_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3,
		normal: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2) -> void:
	st.set_normal(normal)
	st.set_uv(ua)
	st.add_vertex(a)
	st.set_normal(normal)
	st.set_uv(ub)
	st.add_vertex(b)
	st.set_normal(normal)
	st.set_uv(uc)
	st.add_vertex(c)
	st.set_normal(normal)
	st.set_uv(ua)
	st.add_vertex(a)
	st.set_normal(normal)
	st.set_uv(uc)
	st.add_vertex(c)
	st.set_normal(normal)
	st.set_uv(ud)
	st.add_vertex(d)


func _make_tile_material(layer: TileMapLayer, key: Vector3i) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = preload("res://scenes/world3d/tile_terrain.gdshader")
	material.set_shader_parameter("tint", Vector3(terrain_color.r, terrain_color.g, terrain_color.b))
	material.set_shader_parameter("roughness_value", terrain_roughness)
	material.set_shader_parameter("top_texture", top_texture)
	material.set_shader_parameter("top_uv_scale", top_texture_uv_scale)

	# Front faces use the high-res atlas (not the tiny TileSet region) so the
	# tile art stays crisp.
	if terrain_atlas == null:
		return material
	var columns := maxf(float(atlas_grid.x), 1.0)
	var rows := maxf(float(atlas_grid.y), 1.0)
	material.set_shader_parameter("atlas", terrain_atlas)
	material.set_shader_parameter("region", Vector4(
		float(key.y) / columns,
		float(key.z) / rows,
		1.0 / columns,
		1.0 / rows
	))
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
		Color(0.52, 0.36, 0.20, 0.75),
		14,
		45.0,
		0.5
	)


func _on_player_dashed(direction: Vector2) -> void:
	if not event_particles_enabled or _player == null:
		return
	var dir3 := _to_3d(direction).normalized()
	var origin := _to_3d(_player.global_position) + Vector3(0.0, -8.0, 12.0)
	# Celeste-style dash: a burst trailing opposite the dash plus a little puff.
	_spawn_burst(origin, -dir3, Color(0.82, 0.96, 1.0, 0.9), 28, 150.0, 0.35, 55.0, -40.0)
	_spawn_burst(origin, Vector3.UP, Color(0.9, 1.0, 0.95, 0.7), 10, 70.0, 0.3, 120.0, -200.0)


## Death burst, called by the Level when the player dies (also on give-up).
func burst_death(at: Vector2) -> void:
	if not event_particles_enabled:
		return
	_spawn_burst(
		_to_3d(at) + Vector3(0.0, -8.0, 14.0),
		Vector3.UP,
		Color(0.85, 1.0, 0.85, 0.95),
		34,
		130.0,
		0.7,
		180.0,
		-120.0
	)


func _spawn_burst(
	position: Vector3,
	direction: Vector3,
	color: Color,
	amount: int,
	speed: float,
	life: float,
	spread: float = 65.0,
	gravity: float = -150.0
) -> void:
	var particles := _make_particles(color, amount)
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.lifetime = life
	particles.emission_shape = CPUParticles3D.EMISSION_SHAPE_POINT
	particles.direction = direction if direction.length() > 0.01 else Vector3.UP
	particles.spread = spread
	particles.initial_velocity_min = speed * 0.35
	particles.initial_velocity_max = speed
	particles.gravity = Vector3(0.0, gravity, 0.0)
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
	quad.size = Vector2(3.5, 3.5)
	return quad


## Maps a 2D room coordinate (origin top-left, y down) to 3D world space.
func _to_3d(point: Vector2) -> Vector3:
	return Vector3(point.x, -point.y, 0.0)
