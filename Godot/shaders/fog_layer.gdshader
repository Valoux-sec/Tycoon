shader_type spatial;
render_mode blend_mix, unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// Nappe de brume basse hors des pièces, lisible avec la caméra orthographique du jeu
// (les FogVolumes de Godot ne s'affichent pas en projection orthogonale). Le masque
// des pièces est partagé avec la pluie ; le bruit est créé par weather_system.gd.

uniform vec4 fog_color : source_color = vec4(0.72, 0.80, 0.88, 1.0);
uniform float alpha_mul = 0.0;
uniform sampler2D mask_texture : filter_linear, repeat_disable;
// x min, z min, largeur, profondeur de l'emprise du masque.
uniform vec4 mask_bounds = vec4(-48.5, -26.0, 92.0, 64.0);
uniform sampler2D noise_tex : filter_linear, repeat_enable;

void fragment() {
	vec3 world_pos = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;
	// Caméra isométrique : un point (x, y, z) se projette comme le sol (x - y, z + y).
	vec2 vis_xz = vec2(world_pos.x - world_pos.y, world_pos.z + world_pos.y);
	vec2 uv = (vis_xz - mask_bounds.xy) / mask_bounds.zw;
	if (uv.x < 0.0 || uv.x > 1.0 || uv.y < 0.0 || uv.y > 1.0) {
		discard;
	}
	float open = texture(mask_texture, uv).r;
	if (open < 0.02) {
		discard;
	}
	// Trois nappes de bruit qui glissent lentement : la brume s'étire en volutes douces.
	float t = TIME;
	float n1 = texture(noise_tex, world_pos.xz * 0.028 + vec2(t * 0.010, t * 0.004)).r;
	float n2 = texture(noise_tex, world_pos.xz * 0.068 + vec2(-t * 0.015, t * 0.007)).r;
	float n3 = texture(noise_tex, world_pos.xz * 0.140 + vec2(t * 0.021, -t * 0.011)).r;
	float wisp = smoothstep(0.24, 0.80, n1 * 0.55 + n2 * 0.30 + n3 * 0.15);
	vec2 edge = smoothstep(vec2(0.0), vec2(0.06), uv) * (1.0 - smoothstep(vec2(0.94), vec2(1.0), uv));
	float clear_of_rooms = smoothstep(0.0, 0.16, open);
	float density = (0.16 + 0.58 * wisp) * clear_of_rooms * edge.x * edge.y * alpha_mul;
	// Légère variation tonale des volutes pour éviter un aplat uniforme.
	ALBEDO = mix(fog_color.rgb, fog_color.rgb * vec3(0.88, 0.94, 1.04), wisp * 0.35);
	ALPHA = clamp(density, 0.0, 0.78);
}
