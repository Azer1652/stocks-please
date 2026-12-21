shader_type canvas_item;
render_mode unshaded;
// Laid over a CRT's glass: scanlines, rolling band, corner falloff and a lamp reflection.
uniform vec2 px = vec2(180.0, 128.0);
uniform float power : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec2 p = floor(UV * px);
	vec2 c = UV - 0.5;
	float dark = mod(p.y, 2.0) * 0.20;
	dark += smoothstep(0.32, 0.78, length(c * vec2(1.0, 1.1))) * 0.62;
	float band = fract(UV.y - TIME * 0.11);
	float lift = smoothstep(0.12, 0.0, abs(band - 0.5)) * 0.045 + 0.012 * sin(TIME * 47.0);
	vec2 corner = abs(c) * px - (px * 0.5 - 7.0);
	if (length(max(corner, 0.0)) > 7.0) { dark = 1.0; lift = 0.0; }
	float glare = smoothstep(0.02, 0.0, abs((UV.x - 0.80) + (UV.y - 0.2) * 0.55) - 0.045) * smoothstep(0.55, 0.05, UV.y) * 0.05;
	vec3 add = vec3(0.35, 1.0, 0.6) * max(lift, 0.0) + vec3(1.0) * glare;
	float a = clamp(dark + (1.0 - power), 0.0, 1.0);
	float m = max(add.r, max(add.g, add.b));
	COLOR = vec4(add / max(a + m, 0.001), clamp(a + m, 0.0, 1.0));
}
