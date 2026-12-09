shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// Terrain boxes built from the TileMapLayer. The front face (+Z, toward the
// player/camera) shows the tile atlas art; every other face (the floor, ceiling
// and inner walls the player is "inside" of) uses the pure grass top texture.

uniform sampler2D atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform vec4 region = vec4(0.0, 0.0, 1.0, 1.0);
uniform sampler2D top_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float top_uv_scale = 0.25;
uniform vec3 tint : source_color = vec3(1.0, 1.0, 1.0);
uniform float roughness_value : hint_range(0.0, 1.0) = 0.9;

void fragment() {
	vec3 color;
	if (NORMAL.z > 0.5) {
		vec2 uv = region.xy + fract(UV) * region.zw;
		color = texture(atlas, uv).rgb;
	} else {
		color = texture(top_texture, UV * top_uv_scale).rgb;
	}
	ALBEDO = color * tint;
	ROUGHNESS = roughness_value;
}