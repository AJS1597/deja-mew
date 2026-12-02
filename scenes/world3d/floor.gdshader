shader_type spatial;
render_mode cull_back, depth_draw_opaque, blend_mix, diffuse_burley, specular_schlick_ggx;

// Ground plane for the pseudo-3D backdrop. Tiles the texture in world XZ so it
// never stretches, and fades out with distance so the far edge melts into the
// 2D sky instead of ending in a hard line (an orthographic camera has no
// natural horizon).

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float uv_scale = 0.01;
uniform vec3 tint : source_color = vec3(0.62, 0.66, 0.60);
uniform float fade_start = 240.0;
uniform float fade_end = 780.0;
uniform float roughness_value : hint_range(0.0, 1.0) = 0.95;

varying float back_distance;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	back_distance = -world.z;
}

void fragment() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec4 tex = texture(albedo_texture, world.xz * uv_scale);
	ALBEDO = tex.rgb * tint;
	ROUGHNESS = roughness_value;
	float fade = 1.0 - smoothstep(fade_start, fade_end, back_distance);
	ALPHA = fade;
}
