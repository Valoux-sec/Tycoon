shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Onde de choc discrète des gouttes de pluie au sol, uniquement hors des pièces.
// Chaque particule PlaneMesh est posée à plat ; le masque partagé écarte les pièces.

uniform vec4 splash_color : source_color = vec4(0.78, 0.88, 1.0, 0.55);
uniform float alpha_mul = 0.0;
uniform sampler2D mask_texture : filter_nearest, repeat_disable;
uniform vec4 mask_bounds = vec4(-48.5, -26.0, 92.0, 64.0);

float masked_at(vec2 xz) {
	vec2 uv = (xz - mask_bounds.xy) / mask_bounds.zw;
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		return 0.0;
	}
	return texture(mask_texture, uv).r < 0.5 ? 1.0 : 0.0;
}

void fragment() {
	if (alpha_mul <= 0.002) {
		discard;
	}
	vec3 world_pos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (masked_at(world_pos.xz) > 0.5) {
		discard;
	}
	vec2 p = UV * 2.0 - 1.0;
	float d = length(p);
	// Phase par cellule monde : les ronds ne pulsent pas tous en même temps.
	float cell = fract(sin(dot(floor(world_pos.xz * 1.7), vec2(12.9898, 78.233))) * 43758.5453);
	float t = fract(TIME * 2.25 + cell);
	float radius = 0.16 + 0.62 * t;
	float ring = 1.0 - smoothstep(0.0, 0.11, abs(d - radius));
	float fade = (1.0 - t) * (1.0 - t) * smoothstep(1.0, 0.82, d);
	float strength = ring * fade;
	if (strength < 0.012) {
		discard;
	}
	ALBEDO = splash_color.rgb;
	ALPHA = clamp(splash_color.a * alpha_mul * strength, 0.0, 1.0);
}
