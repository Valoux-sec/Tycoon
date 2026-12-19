shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, shadows_disabled;

uniform float progress : hint_range(0.0, 1.0) = 0.5;
uniform vec4 fill_color : source_color = vec4(0.35, 0.9, 0.62, 1.0);
uniform vec4 bg_color : source_color = vec4(0.42, 0.46, 0.5, 0.88);
uniform float radius = 0.36;
uniform float thickness = 0.125;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float d = abs(r - radius);
	float half_thick = thickness * 0.5;
	if (d > half_thick) {
		discard;
	}
	float aa = max(fwidth(d) * 1.25, 0.004);
	float edge = 1.0 - smoothstep(half_thick - aa, half_thick, d);
	// Angle starting at the top and going clockwise.
	float ang = atan(p.x, p.y);
	if (ang < 0.0) {
		ang += TAU;
	}
	float frac = ang / TAU;
	vec4 col = frac <= progress ? fill_color : bg_color;
	// Small rounded look at the start/end of the filled arc.
	ALBEDO = col.rgb;
	ALPHA = col.a * edge;
}
