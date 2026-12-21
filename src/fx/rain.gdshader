shader_type canvas_item;
// Rain on glass over the city: falling streaks outside, slow beads running down the pane.
uniform float heavy : hint_range(0.0, 1.0) = 0.4;
uniform float flash : hint_range(0.0, 1.0) = 0.0;
uniform vec2 px = vec2(204.0, 96.0);

float h(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453); }

void fragment() {
	vec2 p = floor(UV * px);
	vec2 off = vec2(0.0);
	float bead = 0.0;
	for (int i = 0; i < 2; i++) {
		float w = i == 0 ? 11.0 : 7.0;
		float c = floor(p.x / w);
		float sp = 3.0 + h(vec2(c, float(i))) * 14.0;
		float y = mod(p.y - TIME * sp * (0.4 + heavy) - h(vec2(c, 7.0 + float(i))) * 180.0, 60.0 + h(vec2(c, 3.0)) * 90.0);
		float x = p.x - (c + 0.2 + 0.6 * h(vec2(c, 9.0))) * w - round(sin(p.y * 0.21 + c) * 0.8);
		if (abs(x) < 1.0) {
			if (y < 3.0) { bead = 1.0; off = vec2(3.0, -5.0); }
			else if (y < 26.0) { off = vec2(1.0, 0.0); bead = max(bead, 0.12); }
		}
	}
	vec3 col = texture(TEXTURE, UV + off * TEXTURE_PIXEL_SIZE).rgb;
	float streak = 0.0;
	for (int k = 0; k < 2; k++) {
		vec2 q = p + vec2(p.y * 0.18, 0.0);
		float lane = floor(q.x / 2.0) + float(k) * 71.0;
		float sp = 190.0 + 120.0 * h(vec2(lane, 1.0));
		float yy = mod(q.y - TIME * sp - h(vec2(lane, 2.0)) * 300.0, 130.0);
		if (h(vec2(lane, floor(TIME * 1.3) + float(k))) < 0.12 + heavy * 0.45 && yy < 9.0) streak = 1.0;
	}
	col += streak * (0.05 + 0.10 * heavy) + bead * 0.13;
	col += flash * vec3(0.55, 0.62, 0.8);
	COLOR = vec4(col, 1.0);
}
