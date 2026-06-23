// Four-ingredient CRT effect: scanlines, barrel distortion, vignette, flicker.
// Apply as a ShaderMaterial on a Sprite2D/TextureRect whose texture is the terminal's
// ViewportTexture. It samples the node's OWN texture (TEXTURE), NOT hint_screen_texture —
// the latter binds the screen buffer behind the node and double-images inside SubViewports.

shader_type canvas_item;

uniform float scanline_intensity : hint_range(0.0, 1.0) = 0.3;
uniform float barrel_strength    : hint_range(0.0, 1.0) = 0.15;
uniform float vignette_strength  : hint_range(0.0, 2.0) = 0.6;
uniform float flicker_speed      : hint_range(0.0, 20.0) = 8.0;
uniform float time_uniform = 0.0;  // updated each frame from TradeScreen.gd

void fragment() {
	vec2 uv = UV;
	vec2 center = uv - 0.5;

	// 1. Barrel distortion — curves screen edges inward like a real CRT tube
	float dist = dot(center, center);
	uv = uv + center * dist * barrel_strength;

	// Pixels outside 0–1 after distortion are the CRT bezel — render black
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		COLOR = vec4(0.0, 0.0, 0.0, 1.0);
		return;
	}

	vec4 col = texture(TEXTURE, uv);

	// 2. Scanlines — alternating dark horizontal bands every ~2 pixels
	float scan = sin(uv.y * 1080.0 * 3.14159) * 0.5 + 0.5;
	col.rgb *= 1.0 - (scanline_intensity * (1.0 - scan));

	// 3. Vignette — darkens the corners
	float vignette = 1.0 - dot(center * 1.5, center * 1.5);
	col.rgb *= mix(1.0, vignette, vignette_strength);

	// 4. Subtle brightness flicker
	float flicker = 1.0 - 0.02 * sin(time_uniform * flicker_speed);
	col.rgb *= flicker;

	COLOR = col;
}
