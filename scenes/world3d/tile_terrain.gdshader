shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Voxel terrain built from a TileMapLayer. Vertex UVs are in tile units, so the
// shader maps each unit cell into the tile's atlas region, letting merged slabs
// repeat the tile art instead of smearing it or bleeding into other atlas tiles.
// Upward-facing (+Y) faces use the dedicated top texture as the pseudo-3D floor.

uniform sampler2D atlas : source_color, filter_nearest, repeat_disable;
uniform sampler2D top_texture : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 region = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec3 tint : source_color = vec3(1.0, 1.0, 1.0);
uniform float roughness_value : hint_range(0.0, 1.0) = 0.9;
uniform float top_uv_scale = 1.0;
uniform float use_top = 0.0;

void fragment() {
	vec2 atlas_uv = region.xy + fract(UV) * region.zw;
	vec3 color = texture(atlas, atlas_uv).rgb;
	if (use_top > 0.5 && NORMAL.y > 0.5) {
		color = texture(top_texture, UV * top_uv_scale).rgb;
	}
	ALBEDO = color * tint;
	ROUGHNESS = roughness_value;
}