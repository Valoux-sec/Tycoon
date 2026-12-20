shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;
// Déformation procédurale des personnages GLB (un seul maillage, sans squelette).
// Les jambes, les bras et la tête sont pliés autour de pivots fixes pour donner
// une marche, une pose assise et un geste de travail lisibles. La texture et les
// couleurs de sommets d'origine sont conservées à l'identique.
// Les hauteurs de pivots sont proportionnelles à la taille du maillage (body_scale,
// calculé depuis l'AABB du GLB) ; les seuils horizontaux correspondent au gabarit
// chibi commun aux personnages de Prison Empire Tycoon.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
uniform float body_scale = 1.0;
uniform float hip_left : hint_range(-1.6, 1.6) = 0.0;
uniform float hip_right : hint_range(-1.6, 1.6) = 0.0;
uniform float knee_left : hint_range(0.0, 2.0) = 0.0;
uniform float knee_right : hint_range(0.0, 2.0) = 0.0;
uniform float arm_left : hint_range(-1.2, 1.8) = 0.0;
uniform float arm_right : hint_range(-1.2, 1.8) = 0.0;
uniform float elbow_left : hint_range(-0.4, 1.8) = 0.0;
uniform float elbow_right : hint_range(-0.4, 1.8) = 0.0;
uniform float spread_left : hint_range(-0.2, 1.0) = 0.0;
uniform float spread_right : hint_range(-0.2, 1.0) = 0.0;
uniform float head_pitch : hint_range(-0.5, 0.7) = 0.0;
uniform float head_yaw : hint_range(-0.9, 0.9) = 0.0;

varying vec4 v_col;

vec3 rot_x(vec3 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec3(p.x, p.y * c - p.z * s, p.y * s + p.z * c);
}

vec3 rot_y(vec3 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec3(p.x * c + p.z * s, p.y, -p.x * s + p.z * c);
}

vec3 rot_z(vec3 p, float a) {
	float c = cos(a);
	float s = sin(a);
	return vec3(p.x * c - p.y * s, p.x * s + p.y * c, p.z);
}

void vertex() {
	v_col = COLOR;
	vec3 p = VERTEX;
	float hs = body_scale;
	float hip_y = 0.52 * hs;
	float knee_y = 0.27 * hs;
	float shoulder_y = 1.27 * hs;
	float neck_y = 1.40 * hs;

	// ── Jambes : rotation à la hanche, puis au genou (pivot transformé) ──
	float leg_w = 1.0 - smoothstep(hip_y - 0.01, hip_y + 0.08, p.y);
	if (leg_w > 0.001) {
		float side = smoothstep(-0.015, 0.015, p.x);
		float hip = mix(hip_left, hip_right, side);
		vec3 hip_p = vec3(0.0, hip_y, 0.0);
		vec3 moved = hip_p + rot_x(p - hip_p, -hip);

		float knee_w = 1.0 - smoothstep(knee_y - 0.02 * hs, knee_y + 0.09 * hs, p.y);
		if (knee_w > 0.001) {
			float knee = mix(knee_left, knee_right, side);
			vec3 knee_p = hip_p + rot_x(vec3(0.0, knee_y, 0.0) - hip_p, -hip);
			moved = mix(moved, knee_p + rot_x(moved - knee_p, knee), knee_w);
		}
		p = mix(p, moved, leg_w);
	}

	// ── Bras : écartement latéral puis rotation à l'épaule, coude inclus ──
	float ax = abs(p.x);
	float arm_w = smoothstep(0.300, 0.330, ax);
	float hand_band = smoothstep(0.275, 0.300, ax)
		* smoothstep(0.52 * hs, 0.56 * hs, p.y) * (1.0 - smoothstep(0.63 * hs, 0.70 * hs, p.y));
	float shoulder_band = smoothstep(0.275, 0.305, ax)
		* smoothstep(1.16 * hs, 1.23 * hs, p.y) * (1.0 - smoothstep(1.29 * hs, 1.35 * hs, p.y));
	arm_w = max(arm_w, max(hand_band, shoulder_band));
	arm_w *= 1.0 - smoothstep(1.30 * hs, 1.36 * hs, p.y);
	if (arm_w > 0.001) {
		float side = smoothstep(-0.02, 0.02, p.x);
		float arm = mix(arm_left, arm_right, side);
		float spread = mix(spread_left, spread_right, side) * mix(-1.0, 1.0, side);
		vec3 shoulder_p = vec3(sign(p.x) * 0.33, shoulder_y, 0.0);
		vec3 rel = rot_z(p - shoulder_p, spread);
		vec3 moved = shoulder_p + rot_x(rel, -arm);
		// Coude : le bas du bras se plie vers l'avant sans modifier l'épaule.
		float elbow_w = 1.0 - smoothstep(0.88 * hs, 0.98 * hs, p.y);
		if (elbow_w > 0.001) {
			float elbow = mix(elbow_left, elbow_right, side);
			vec3 elbow_rest = vec3(sign(p.x) * 0.40, 0.90 * hs, 0.0);
			vec3 elbow_rel = rot_z(elbow_rest - shoulder_p, spread);
			vec3 elbow_p = shoulder_p + rot_x(elbow_rel, -arm);
			moved = mix(moved, elbow_p + rot_x(moved - elbow_p, -elbow), elbow_w);
		}
		p = mix(p, moved, arm_w);
	}

	// ── Tête : hochement et regard tournant autour du cou ──
	float head_w = smoothstep(neck_y - 0.03 * hs, neck_y + 0.06 * hs, p.y);
	if (head_w > 0.001) {
		vec3 neck_p = vec3(0.0, neck_y, 0.0);
		vec3 rel = rot_y(p - neck_p, head_yaw);
		p = mix(p, neck_p + rot_x(rel, -head_pitch), head_w);
	}

	VERTEX = p;
}

void fragment() {
	ALBEDO = texture(albedo_tex, UV).rgb * v_col.rgb;
}
