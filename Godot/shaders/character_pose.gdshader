shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_opaque;
// Déformation procédurale des personnages GLB (maillages low-poly sans squelette).
// Les jambes, les bras et la tête sont pliés autour de pivots fixes pour donner
// une marche, une pose assise et un geste de travail lisibles. La texture et les
// couleurs de sommets d'origine sont conservées à l'identique.
// Les hauteurs de pivots sont proportionnelles à la taille du maillage (body_scale,
// calculé depuis l'AABB du GLB). Les pièces de bras sont repérées par le masque UV2
// (x = bras +X, y = bras -X, 1 = sommet du bras) construit par ApkAssetLibrary ;
// sans ce masque (uv2_mask = 0), les bras restent à leur pose de repos.

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_disable;
// Teinte d'éclairage ambiant (jour = blanc, crépuscule = chaud, nuit = bleu sombre) :
// le GLB est non éclairé pour garder ses couleurs d'origine, cette teinte le fond
// dans l'ambiance de l'heure sans dégrader son visage.
uniform vec3 light_tint : source_color = vec3(1.0, 1.0, 1.0);
uniform float body_scale = 1.0;
uniform float uv2_mask = 0.0;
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

	// ── Bras : chaque sommet porte dans UV2 son appartenance à une pièce de bras
	//    (x = bras +X, y = bras -X). Les pièces de bras sont des maillages séparés :
	//    elles tournent en bloc autour de l'épaule, sans étirer le buste. Le bas du bras
	//    (main, avant-bras ou bas de manche) se plie vers l'avant autour du coude.
	float arm_w = 0.0;
	float right = 0.0;
	if (uv2_mask > 0.5) {
		float wr = step(0.5, UV2.x);
		float wl = step(0.5, UV2.y);
		arm_w = max(wr, wl);
		right = wr / max(arm_w, 0.0001);
	}
	if (arm_w > 0.001) {
		// Calcul depuis VERTEX (et non p déjà plié par les jambes) : les mains basses
		// ne reçoivent jamais la rotation des hanches.
		float arm = mix(arm_left, arm_right, right);
		float spread = mix(spread_left, spread_right, right) * mix(-1.0, 1.0, right);
		vec3 shoulder_p = vec3(sign(VERTEX.x) * 0.33, shoulder_y, 0.0);
		vec3 rel = rot_z(VERTEX - shoulder_p, spread);
		vec3 moved = shoulder_p + rot_x(rel, -arm);
		float elbow_w = 1.0 - smoothstep(0.90 * hs, 1.02 * hs, VERTEX.y);
		if (elbow_w > 0.001) {
			float elbow = mix(elbow_left, elbow_right, right);
			vec3 elbow_rest = vec3(sign(VERTEX.x) * 0.33, 0.96 * hs, 0.0);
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
	ALBEDO = texture(albedo_tex, UV).rgb * v_col.rgb * light_tint;
}
