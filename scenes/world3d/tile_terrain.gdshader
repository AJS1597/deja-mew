shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Voxel terrain built from a TileMapLayer. Vertex UVs are in tile units, so the
// shader maps each unit cell into the tile's atlas region, letting merged slabs
// repeat the tile art instead of smearing it or bleeding into other atlas tiles.

uniform sampler2D atlas : source_color, filter_nearest, repeat_disable;
uniform vec4 region = vec4(0.0, 0.0, 1.0, 1.0);
uniform vec3 tint : source_color = vec3(1.0, 1.0, 1.0);
uniform float roughness_value : hint_range(0.0, 1.0) = 0.9;

void fragment() {
	vec2 uv = region.xy + fract(UV) * region.zw;
	vec4 atlas_color = texture(atlas, uv);
	ALBEDO = atlas_color.rgb * tint;
	ROUGHNESS = roughness_value;
}
