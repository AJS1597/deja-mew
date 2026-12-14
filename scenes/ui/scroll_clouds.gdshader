shader_type canvas_item;
render_mode unshaded;

// Scrolls a cloud texture to the right (the sampled UV moves left) and wraps.
// The CanvasItem needs texture_repeat enabled so the texture tiles.
uniform float speed = 0.015;

void fragment() {
	vec2 uv = UV - vec2(speed * TIME, 0.0);
	COLOR = texture(TEXTURE, uv);
}
