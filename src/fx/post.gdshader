shader_type canvas_item;
// Runs at window resolution over the 640x360 picture: mood, not legibility.
uniform float heat : hint_range(0.0, 1.0) = 0.0;      // the room goes cold as they close in
uniform float glow : hint_range(-1.0, 1.0) = 0.0;     // +win warms, -loss reddens
uniform float crt : hint_range(0.0, 1.0) = 0.0;       // full-screen terminal
uniform float fade : hint_range(0.0, 1.0) = 0.0;
uniform float hit : hint_range(0.0, 1.0) = 0.0;       // impact: colour fringing
uniform vec2 shake = vec2(0.0);
const vec2 RES = vec2(640.0, 360.0);

float n(vec2 p) { return fract(sin(dot(p, vec2(12.9898, 78.233))) * 43758.5453); }

void fragment() {
	vec2 uv = UV + shake / RES;
	vec2 c = uv - 0.5;
	uv += c * dot(c, c) * 0.022 * crt;
	// hard pixels at whole-number scales, a one-screen-pixel blend at the seams of any other size
	vec2 at = uv * RES;
	vec2 seam = floor(at + 0.5);
	vec2 q = (seam + clamp((at - seam) / max(fwidth(at), vec2(0.0001)), -0.5, 0.5)) / RES;
	float ab = (hit * 2.0 + crt * 0.35) / RES.x;
	vec3 col = vec3(texture(TEXTURE, q + vec2(ab, 0.0)).r, texture(TEXTURE, q).g, texture(TEXTURE, q - vec2(ab, 0.0)).b);
	if (crt > 0.0) {
		vec3 bloom = vec3(0.0);
		for (int i = -2; i <= 2; i++) for (int j = -1; j <= 1; j++) bloom += texture(TEXTURE, uv + vec2(float(i) * 1.6, float(j) * 1.6) / RES).rgb;
		col += bloom / 15.0 * 0.34 * crt;
		col *= 1.0 - 0.26 * crt * (0.5 + 0.5 * cos(uv.y * RES.y * 6.28318));
	}
	float l = dot(col, vec3(0.3, 0.59, 0.11));
	col = mix(col, vec3(l) * vec3(0.86, 0.97, 1.12), heat * 0.55);
	col *= mix(vec3(1.0), glow > 0.0 ? vec3(1.10, 1.10, 0.92) : vec3(1.25, 0.72, 0.70), abs(glow));
	col *= 1.0 - smoothstep(0.42, 0.95, length(c * vec2(1.0, 0.9))) * (0.55 + heat * 0.35);
	col += (n(floor(uv * RES) + fract(TIME) * 61.0) - 0.5) * 0.022;
	if (uv.x < 0.0 || uv.y < 0.0 || uv.x > 1.0 || uv.y > 1.0) col = vec3(0.0);
	COLOR = vec4(mix(col, vec3(0.0), fade), 1.0);
}
