class_name CharacterVisual
extends Node3D
## Personnages du jeu (clients, piétons, techniciens, caissiers, gérant).
## Avec un modèle GLB de Prison Empire Tycoon, seuls le GLB, son visage fusionné (un maillage,
## un matériau partagé) et le donut sont construits ; aucun rig procédural caché.
## Sans asset APK, le rig chibi procédural complet reste construit et animé (repli).

const APK := preload("res://scripts/apk_asset_library.gd")
const DONUT_SHADER := preload("res://shaders/donut.gdshader")
const POSE_SHADER := preload("res://shaders/character_pose.gdshader")
const POSE_SHADER_PATH := "res://shaders/character_pose.gdshader"
static var _donut_quad: QuadMesh
const DONUT_HEIGHT := 2.5
const POSE_KEYS: Array = ["hip_left", "hip_right", "knee_left", "knee_right", "arm_left", "arm_right", "elbow_left", "elbow_right", "spread_left", "spread_right", "head_pitch", "head_yaw"]
const LEG_LENGTH := 0.52
const BASE_STRIDE_AMP := 0.62
const POSE_EPSILON := 0.0008
static var _apk_face_cache: Dictionary = {}
static var _apk_face_mat: StandardMaterial3D

## Ancrage du visage sur chaque GLB : (hauteur des yeux / hauteur totale, plan avant du
## visage en mètres pour 1,80 m), relevé modèle par modèle car casques, chapeaux et
## coiffures décalent fortement le visage. La table évite de refaire l'intersection du
## maillage à chaque apparition.
const APK_FACE_ANCHORS := {
	"ch_P08_prisoner_man_02_Thin_redeemed": Vector2(0.860, -0.1610),
	"ch_P08_prisoner_woman_01_Thin_redeemed": Vector2(0.860, -0.1573),
	"ch_P08_prisoner_woman_02_Thin_redeemed": Vector2(0.850, -0.2577),
	"ch_P08_prisoner_woman_03_Strong_redeemed": Vector2(0.855, -0.1682),
	"ch_P08_prisoner_woman_04_Strong_redeemed": Vector2(0.855, -0.2244),
	"ch_P08_prisoner_woman_05_fat_redeemed": Vector2(0.870, -0.1120),
	"ch_P08_prisoner_woman_06_fat_redeemed": Vector2(0.870, -0.1415),
	"ch_PE00_prisoner_13_strong_redeemd": Vector2(0.910, -0.1693),
	"ch_alcaide_01": Vector2(0.885, -0.1586),
	"ch_builder_01": Vector2(0.850, -0.1410),
	"ch_builder_03": Vector2(0.850, -0.1410),
	"ch_builder_new_03": Vector2(0.850, -0.1410),
	"ch_manager_assistant_manager": Vector2(0.865, -0.1778),
	"ch_prisoner_man_mid_01_redeemed": Vector2(0.870, -0.1621),
	"ch_prisoner_man_mid_05_redeemed": Vector2(0.885, -0.1684),
	"ch_prisoner_man_mid_10_redeemed": Vector2(0.900, -0.1842),
	"ch_prisoner_man_mid_12_redeemed": Vector2(0.910, -0.1471),
	"ch_social_assistant_01": Vector2(0.875, -0.2007),
	"ch_social_assistant_02": Vector2(0.870, -0.2372),
	"ch_social_assistant_03": Vector2(0.875, -0.1603),
	"ch_social_assistant_04": Vector2(0.845, -0.1651),
	"ch_social_assistant_05": Vector2(0.875, -0.2025),
	"ch_workshop_manager_01": Vector2(0.875, -0.1546),
	"ch_workshop_manager_02": Vector2(0.875, -0.1637),
	"ch_workshop_manager_03": Vector2(0.870, -0.1659),
	"ch_workshop_manager_04": Vector2(0.865, -0.1478),
}
const APK_FACE_DEFAULT_ANCHOR := Vector2(0.865, -0.17)
## Modèles dont le GLB porte déjà un masque de soudure : aucun visage rapporté.
const APK_FACE_MASKED: Array = ["ch_worker_thin", "ch_worker_strong", "ch_worker_fat"]
## Modèles dont la texture GLB dessine déjà la bouche ou la barbe : yeux et sourcils seuls.
const APK_FACE_PAINTED_MOUTH: Array = [
	"ch_alcaide_01", "ch_workshop_manager_01", "ch_workshop_manager_02",
	"ch_PE00_prisoner_13_strong_redeemd", "ch_prisoner_man_mid_05_redeemed",
	"ch_prisoner_man_mid_10_redeemed", "ch_prisoner_man_mid_12_redeemed",
]

const SHIRT_PALETTE: Array = [
	Color(0.89, 0.32, 0.28), Color(0.96, 0.62, 0.20), Color(0.24, 0.58, 0.88),
	Color(0.30, 0.72, 0.46), Color(0.62, 0.40, 0.84), Color(0.92, 0.44, 0.63),
	Color(0.20, 0.72, 0.70), Color(0.96, 0.82, 0.35), Color(0.93, 0.93, 0.90),
	Color(0.26, 0.32, 0.44),
]
const PANTS_PALETTE: Array = [
	Color(0.20, 0.28, 0.44), Color(0.16, 0.19, 0.26), Color(0.36, 0.30, 0.24),
	Color(0.27, 0.34, 0.30), Color(0.42, 0.44, 0.48),
]
const HAIR_PALETTE: Array = [
	Color(0.10, 0.08, 0.07), Color(0.25, 0.15, 0.09), Color(0.42, 0.25, 0.12),
	Color(0.62, 0.41, 0.20), Color(0.86, 0.65, 0.30), Color(0.72, 0.30, 0.16),
	Color(0.52, 0.52, 0.56), Color(0.85, 0.85, 0.88),
]
const SKIN_PALETTE: Array = [
	Color(0.98, 0.80, 0.67), Color(0.90, 0.68, 0.52), Color(0.76, 0.53, 0.38),
	Color(0.58, 0.39, 0.27), Color(0.42, 0.28, 0.19), Color(1.0, 0.86, 0.76),
]
const ACCENT_PALETTE: Array = [
	Color(0.16, 0.45, 0.68), Color(0.82, 0.34, 0.26), Color(0.28, 0.62, 0.44),
	Color(0.86, 0.62, 0.20), Color(0.56, 0.36, 0.72), Color(0.90, 0.46, 0.58),
]

var style: String = "customer"
var female: bool = false
var rig: Node3D
var head_root: Node3D
var arm_pivots: Array = []
var leg_pivots: Array = []
var donut: MeshInstance3D
var donut_mat: ShaderMaterial
var _eye_roots: Array = []
var _walk_time: float = 0.0
var _was_moving: bool = false
var _idle_time: float = 0.0
var _blink_time: float = 0.0
var _donut_visible: bool = false
var _seed: int = 0
var apk_model: Node3D
var apk_pose_mat: ShaderMaterial
var apk_face_root: Node3D
var apk_face_mesh: MeshInstance3D
var _apk_face_open_mesh: ArrayMesh
var _apk_face_closed_mesh: ArrayMesh
var _face_blink_closed: bool = false
var _light_tint: Color = Color.WHITE
var _pose: Dictionary = {}
var _pose_target: Dictionary = {}
var _pushed_pose: Dictionary = {}
var _walk_omega: float = 10.5
var _stride_amp: float = BASE_STRIDE_AMP
var _last_yaw: float = 0.0
var _yaw_rate: float = 0.0
var _yaw_init: bool = false

func _init(p_style: String = "customer", seed_value: int = 0, p_female: bool = false) -> void:
	style = p_style
	female = p_female
	_build(seed_value)

func _pick(palette: Array, shift: int = 0) -> Color:
	return palette[absi(_seed * 7 + shift * 13) % palette.size()]

func _shake(mi: MeshInstance3D, cast: bool) -> MeshInstance3D:
	if not cast:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO, cast: bool = true) -> MeshInstance3D:
	return _shake(PropFactory.box(parent, size, pos, color, rot_deg), cast)

func _sph(parent: Node3D, radius: float, pos: Vector3, color: Color, scale: Vector3 = Vector3.ONE, cast: bool = true, smooth: bool = false) -> MeshInstance3D:
	# Segments passés à la fabrique : les maillages mis en cache ne sont jamais mutés ici.
	var mi := PropFactory.sphere(parent, radius, pos, color, scale, null, "", 24 if smooth else 16, 12 if smooth else 8)
	return _shake(mi, cast)

func _cyl(parent: Node3D, r_top: float, r_bottom: float, height: float, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO, cast: bool = true, segments: int = 16) -> MeshInstance3D:
	return _shake(PropFactory.cyl(parent, r_top, r_bottom, height, pos, color, rot_deg, null, segments), cast)

func _cap(parent: Node3D, radius: float, height: float, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO, cast: bool = true) -> MeshInstance3D:
	return _shake(PropFactory.capsule(parent, radius, height, pos, color, rot_deg, null, "", 16, 6), cast)

func _rod(parent: Node3D, a: Vector3, b: Vector3, radius: float, color: Color, cast: bool = false) -> MeshInstance3D:
	var d := b - a
	var length := d.length()
	if length < 0.001:
		return null
	var mi := _cyl(parent, radius, radius, length, (a + b) * 0.5, color, Vector3.ZERO, cast, 8)
	mi.quaternion = Quaternion(Vector3.UP, d / length)
	return mi

func _build(seed_value: int) -> void:
	_seed = absi(seed_value)
	var v := _seed
	rig = Node3D.new()
	rig.name = "Rig"
	add_child(rig)
	# Un GLB est disponible : aucun corps procédural caché n'est construit (environ
	# 70 maillages et 3 ms par acteur en moins).
	var target_height := 1.88 if style == "manager" else 1.80
	var apk_actor := APK.character_model(style, _seed, female, target_height)
	if apk_actor != null:
		_build_apk_actor(apk_actor, target_height)
		return
	var is_tech := style == "tech"
	var is_manager := style == "manager"
	var is_cashier := style == "cashier"
	var is_customer := not is_tech and not is_manager and not is_cashier
	var is_ped := style == "pedestrian"

	var skin := _pick(SKIN_PALETTE, 1)
	var hair := _pick(HAIR_PALETTE, 2)
	var accent := _pick(ACCENT_PALETTE, 4)
	var shirt := _pick(SHIRT_PALETTE, 0)
	var pants := _pick(PANTS_PALETTE, 3)
	var shoe_color := Color(0.14, 0.15, 0.19)
	var sole_color := Color(0.70, 0.72, 0.75)
	var torso_color := shirt
	var arm_color := shirt
	var collar_color := shirt.darkened(0.18)
	var belt_color := Color(0.17, 0.14, 0.12)
	var buckle_color := Color(0.86, 0.86, 0.82)
	var long_sleeves := false
	var skirt := false
	var skirt_color := pants
	var look := 0
	var inner_color := shirt.lightened(0.35)
	var stripe_color := Color(0.96, 0.96, 0.93)
	var print_color := Color(0.96, 0.96, 0.94)
	var glasses := 0
	var beard := 0
	var hair_id := 0
	var hat_mode := ""
	var hat_color := accent
	var headphones := false
	var headset := false
	var backpack := false
	var bag := false
	var bow := false
	var badge := false
	var hi_vis := false

	if is_tech:
		# Gilet haute visibilité jaune, manches bleu pétrole, casque de chantier blanc.
		torso_color = Color(0.98, 0.80, 0.20)
		hi_vis = true
		arm_color = Color(0.13, 0.36, 0.50)
		collar_color = Color(0.16, 0.42, 0.56)
		pants = Color(0.16, 0.21, 0.30)
		shoe_color = Color(0.26, 0.18, 0.11)
		sole_color = Color(0.16, 0.14, 0.12)
		belt_color = Color(0.20, 0.14, 0.09)
		long_sleeves = true
		hat_mode = "hardhat"
		hat_color = Color(0.95, 0.96, 0.93)
		badge = true
		hair_id = [0, 1, 3, 4][v % 4] if not female else [0, 3, 0, 3][v % 4]
	elif is_manager:
		# Polo orange du gérant, casquette orange à logo blanc, badge de direction.
		shirt = Color(0.90, 0.48, 0.15)
		torso_color = shirt
		arm_color = shirt
		collar_color = shirt.lightened(0.16)
		pants = Color(0.16, 0.20, 0.30)
		shoe_color = Color(0.22, 0.15, 0.10)
		sole_color = Color(0.18, 0.14, 0.11)
		hat_mode = "cap"
		hat_color = Color(0.93, 0.50, 0.16)
		badge = true
		look = 4
		hair = Color(0.30, 0.20, 0.13)
		hair_id = 3
	elif is_cashier:
		# Tenue crème, tablier vert, casque micro et badge doré.
		shirt = Color(0.95, 0.90, 0.78)
		torso_color = shirt
		arm_color = shirt
		collar_color = Color(0.98, 0.96, 0.90)
		pants = Color(0.17, 0.21, 0.28)
		shoe_color = Color(0.18, 0.17, 0.20)
		sole_color = Color(0.74, 0.74, 0.72)
		belt_color = Color(0.22, 0.16, 0.12)
		headset = true
		beard = 1 if (not female and v % 4 == 1) else 0
		glasses = 1 if (not female and v % 5 == 3) else 0
		hair_id = [1, 2, 4, 0][v % 4] if female else [0, 1, 3, 4][v % 4]
	else:
		# Clients et piétons : tenues, coiffures et accessoires variés.
		look = v % 5
		hair_id = v % 6
		if look == 1:
			inner_color = shirt.darkened(0.12)
			print_color = Color(0.96, 0.96, 0.94)
		elif look == 2:
			inner_color = stripe_color
		elif look == 3:
			# Veste ouverte sur un t-shirt de couleur différente.
			arm_color = accent
			torso_color = accent
			collar_color = accent.darkened(0.2)
		elif look == 4:
			collar_color = shirt.lightened(0.18)
		if female and v % 4 == 1:
			skirt = true
			skirt_color = pants.lerp(accent, 0.4)
			shoe_color = Color(0.72, 0.30, 0.38)
		if not female and v % 3 == 2:
			beard = 2 if v % 2 == 0 else 1
		if v % 5 == 1 or v % 7 == 4:
			glasses = 1
		if v % 11 == 4:
			glasses = 2
		headphones = is_ped and v % 3 == 0 or (not is_ped and not female and v % 13 == 6)
		if not headphones:
			if not female and hair_id != 2:
				if v % 7 == 2:
					hat_mode = "cap"
				elif v % 7 == 5:
					hat_mode = "beanie"
			elif female and hair_id == 0 and v % 9 == 4:
				hat_mode = "beanie"
			elif female and v % 4 == 2 and hair_id != 2:
				bow = true
		backpack = is_ped and v % 2 == 0 or (not is_ped and v % 7 == 3)
		bag = not backpack and (is_ped and v % 3 == 1 or not is_ped and v % 9 == 5)

	# ── Jambes et chaussures ──────────────────────────────────────────────
	for sx in [-0.135, 0.135]:
		var leg := Node3D.new()
		leg.position = Vector3(sx, 0.52, 0.0)
		rig.add_child(leg)
		if skirt:
			_cap(leg, 0.068, 0.34, Vector3(0, -0.20, 0), skin)
			_cyl(leg, 0.072, 0.072, 0.10, Vector3(0, -0.34, 0), Color(0.95, 0.95, 0.93), Vector3.ZERO, false, 12)
		else:
			_cap(leg, 0.086, 0.42, Vector3(0, -0.20, 0), pants)
			_box(leg, Vector3(0.15, 0.05, 0.16), Vector3(0, -0.33, -0.05), pants.darkened(0.14), Vector3.ZERO, false)
		_box(leg, Vector3(0.18, 0.026, 0.36), Vector3(0, -0.498, -0.08), sole_color, Vector3.ZERO, false)
		_box(leg, Vector3(0.17, 0.10, 0.27), Vector3(0, -0.438, -0.035), shoe_color)
		_sph(leg, 0.088, Vector3(0, -0.438, -0.175), shoe_color, Vector3(0.93, 0.58, 1.0))
		leg_pivots.append(leg)

	# ── Bassin, ceinture, torse arrondi ───────────────────────────────────
	if skirt:
		_cyl(rig, 0.21, 0.31, 0.30, Vector3(0, 0.56, 0), skirt_color, Vector3.ZERO, true, 18)
	else:
		_sph(rig, 0.24, Vector3(0, 0.55, 0), pants, Vector3(0.95, 0.50, 0.72), true, true)
	_box(rig, Vector3(0.44, 0.055, 0.31), Vector3(0, 0.605, 0), belt_color, Vector3.ZERO, false)
	_box(rig, Vector3(0.075, 0.06, 0.03), Vector3(0, 0.605, -0.158), buckle_color, Vector3.ZERO, false)
	_sph(rig, 0.31, Vector3(0, 0.86, 0), torso_color, Vector3(0.93, 0.83, 0.68), true, true)
	# Cou et col
	_cyl(rig, 0.105, 0.115, 0.12, Vector3(0, 1.12, 0), skin, Vector3.ZERO, false, 16)
	_cyl(rig, 0.135, 0.16, 0.062, Vector3(0, 1.09, 0), collar_color, Vector3.ZERO, false, 18)

	# ── Détails de tenue ──────────────────────────────────────────────────
	if hi_vis:
		var silver := Color(0.90, 0.94, 0.97)
		var band_lo := _cyl(rig, 0.300, 0.300, 0.058, Vector3(0, 0.82, 0), silver, Vector3.ZERO, false, 22)
		band_lo.scale.z = 0.735
		var band_hi := _cyl(rig, 0.290, 0.290, 0.058, Vector3(0, 0.94, 0), silver, Vector3.ZERO, false, 22)
		band_hi.scale.z = 0.735
		_box(rig, Vector3(0.058, 0.30, 0.03), Vector3(-0.105, 0.88, -0.203), silver, Vector3.ZERO, false)
		_box(rig, Vector3(0.058, 0.30, 0.03), Vector3(0.105, 0.88, -0.203), silver, Vector3.ZERO, false)
		# Poche poitrine et ceinture à outils
		_box(rig, Vector3(0.115, 0.085, 0.025), Vector3(0.155, 0.745, -0.192), torso_color.darkened(0.2), Vector3.ZERO, false)
		_box(rig, Vector3(0.44, 0.075, 0.335), Vector3(0, 0.63, 0), belt_color)
		_box(rig, Vector3(0.14, 0.18, 0.11), Vector3(0.235, 0.56, -0.03), Color(0.62, 0.42, 0.22))
		_box(rig, Vector3(0.035, 0.24, 0.035), Vector3(-0.24, 0.545, -0.04), Color(0.82, 0.86, 0.90), Vector3.ZERO, false)
		_box(rig, Vector3(0.07, 0.05, 0.045), Vector3(-0.24, 0.665, -0.04), Color(0.82, 0.86, 0.90), Vector3.ZERO, false)
		_box(rig, Vector3(0.05, 0.09, 0.05), Vector3(-0.24, 0.425, -0.04), Color(0.86, 0.30, 0.24), Vector3.ZERO, false)
	elif is_cashier:
		var apron := Color(0.15, 0.55, 0.38)
		var apron_dark := Color(0.10, 0.42, 0.29)
		_box(rig, Vector3(0.38, 0.42, 0.035), Vector3(0, 0.80, -0.194), apron)
		_box(rig, Vector3(0.25, 0.25, 0.03), Vector3(0, 0.995, -0.188), apron)
		for sx in [-0.085, 0.085]:
			_box(rig, Vector3(0.036, 0.16, 0.024), Vector3(sx, 1.065, -0.16), apron, Vector3(-20, 0, 0), false)
		_box(rig, Vector3(0.49, 0.05, 0.34), Vector3(0, 0.62, 0), apron_dark, Vector3.ZERO, false)
		_box(rig, Vector3(0.19, 0.12, 0.022), Vector3(0, 0.735, -0.214), apron.lightened(0.08), Vector3.ZERO, false)
		_box(rig, Vector3(0.11, 0.06, 0.02), Vector3(-0.10, 0.965, -0.208), Color(0.98, 0.82, 0.36), Vector3.ZERO, false)
	elif is_manager:
		_box(rig, Vector3(0.05, 0.22, 0.022), Vector3(0, 0.94, -0.206), collar_color, Vector3.ZERO, false)
		_sph(rig, 0.02, Vector3(0, 0.99, -0.22), Color(0.97, 0.97, 0.95), Vector3.ONE, false)
		_sph(rig, 0.02, Vector3(0, 0.915, -0.218), Color(0.97, 0.97, 0.95), Vector3.ONE, false)
		# Cordon et badge du gérant
		_box(rig, Vector3(0.028, 0.24, 0.022), Vector3(-0.06, 0.995, -0.202), Color(0.12, 0.20, 0.34), Vector3(0, 0, 14), false)
		_box(rig, Vector3(0.028, 0.24, 0.022), Vector3(0.06, 0.995, -0.202), Color(0.12, 0.20, 0.34), Vector3(0, 0, -14), false)
		_box(rig, Vector3(0.13, 0.16, 0.028), Vector3(0, 0.845, -0.212), Color(0.96, 0.97, 0.98), Vector3.ZERO, false)
		_box(rig, Vector3(0.085, 0.03, 0.012), Vector3(0, 0.875, -0.23), Color(0.20, 0.45, 0.65), Vector3.ZERO, false)
	elif is_customer:
		if look == 1:
			# Sweat à capuche
			_sph(rig, 0.17, Vector3(0, 1.075, 0.09), torso_color.darkened(0.10), Vector3(1.3, 0.55, 0.85), false)
			_box(rig, Vector3(0.25, 0.14, 0.03), Vector3(0, 0.73, -0.203), torso_color.darkened(0.10), Vector3.ZERO, false)
			_box(rig, Vector3(0.016, 0.12, 0.018), Vector3(-0.055, 0.965, -0.195), print_color, Vector3.ZERO, false)
			_box(rig, Vector3(0.016, 0.12, 0.018), Vector3(0.055, 0.965, -0.195), print_color, Vector3.ZERO, false)
			_sph(rig, 0.022, Vector3(-0.055, 0.90, -0.20), print_color, Vector3.ONE, false)
			_sph(rig, 0.022, Vector3(0.055, 0.90, -0.20), print_color, Vector3.ONE, false)
		elif look == 2:
			var r_lo := _cyl(rig, 0.301, 0.301, 0.055, Vector3(0, 0.80, 0), stripe_color, Vector3.ZERO, false, 22)
			r_lo.scale.z = 0.73
			var r_hi := _cyl(rig, 0.292, 0.292, 0.055, Vector3(0, 0.92, 0), stripe_color, Vector3.ZERO, false, 22)
			r_hi.scale.z = 0.73
		elif look == 3:
			_box(rig, Vector3(0.21, 0.42, 0.03), Vector3(0, 0.84, -0.20), shirt)
			_box(rig, Vector3(0.085, 0.24, 0.035), Vector3(-0.10, 0.995, -0.19), accent.lightened(0.12), Vector3(0, 0, -18), false)
			_box(rig, Vector3(0.085, 0.24, 0.035), Vector3(0.10, 0.995, -0.19), accent.lightened(0.12), Vector3(0, 0, 18), false)
		elif look == 4:
			_box(rig, Vector3(0.06, 0.19, 0.022), Vector3(0, 0.96, -0.204), collar_color, Vector3.ZERO, false)
			_sph(rig, 0.018, Vector3(0, 1.0, -0.218), Color(0.97, 0.97, 0.95), Vector3.ONE, false)
			_sph(rig, 0.018, Vector3(0, 0.93, -0.216), Color(0.97, 0.97, 0.95), Vector3.ONE, false)
			_box(rig, Vector3(0.075, 0.07, 0.022), Vector3(0.14, 0.99, -0.185), shirt.lightened(0.35), Vector3.ZERO, false)
		else:
			# Petit motif sur le t-shirt
			_box(rig, Vector3(0.16, 0.11, 0.022), Vector3(0, 0.89, -0.204), print_color if shirt.get_luminance() < 0.72 else shirt.darkened(0.35), Vector3.ZERO, false)

	if badge and hi_vis:
		_box(rig, Vector3(0.11, 0.085, 0.025), Vector3(-0.15, 0.975, -0.213), Color(0.96, 0.97, 0.98), Vector3.ZERO, false)
		_box(rig, Vector3(0.06, 0.022, 0.012), Vector3(-0.15, 0.99, -0.23), Color(0.20, 0.45, 0.65), Vector3.ZERO, false)

	if backpack:
		var pack_col := accent if not (is_customer and look == 3) else shirt
		_sph(rig, 0.27, Vector3(0, 0.88, 0.255), pack_col, Vector3(0.72, 0.82, 0.52), true, true)
		_box(rig, Vector3(0.25, 0.16, 0.055), Vector3(0, 0.80, 0.405), pack_col.darkened(0.16))
		_box(rig, Vector3(0.06, 0.06, 0.08), Vector3(0, 1.075, 0.25), pack_col.darkened(0.25))
		_box(rig, Vector3(0.055, 0.40, 0.03), Vector3(-0.16, 0.94, -0.183), pack_col.darkened(0.12), Vector3.ZERO, false)
		_box(rig, Vector3(0.055, 0.40, 0.03), Vector3(0.16, 0.94, -0.183), pack_col.darkened(0.12), Vector3.ZERO, false)

	# ── Bras ──────────────────────────────────────────────────────────────
	for i in 2:
		var sx := -0.33 if i == 0 else 0.33
		var arm := Node3D.new()
		arm.position = Vector3(sx, 1.0, 0.0)
		arm.rotation_degrees.z = -9.0 if i == 0 else 9.0
		rig.add_child(arm)
		if long_sleeves:
			_cap(arm, 0.08, 0.34, Vector3(0, -0.15, 0), arm_color)
			_cyl(arm, 0.088, 0.082, 0.045, Vector3(0, -0.285, 0), arm_color.darkened(0.18), Vector3.ZERO, false, 14)
		else:
			_cap(arm, 0.088, 0.21, Vector3(0, -0.065, 0), arm_color)
			_cyl(arm, 0.086, 0.086, 0.036, Vector3(0, -0.165, 0), arm_color.darkened(0.16), Vector3.ZERO, false, 14)
			_cap(arm, 0.064, 0.22, Vector3(0, -0.255, 0), skin)
		_sph(arm, 0.078, Vector3(0, -0.395, 0), skin, Vector3.ONE, true, true)
		arm_pivots.append(arm)
	if bag:
		var bag_col := accent if accent.get_luminance() < 0.6 else Color(0.90, 0.55, 0.24)
		var bag_arm: Node3D = arm_pivots[1]
		_box(bag_arm, Vector3(0.22, 0.26, 0.11), Vector3(0.02, -0.535, 0.0), bag_col)
		_box(bag_arm, Vector3(0.23, 0.05, 0.12), Vector3(0.02, -0.42, 0.0), bag_col.darkened(0.18), Vector3.ZERO, false)
		_box(bag_arm, Vector3(0.018, 0.10, 0.018), Vector3(-0.045, -0.405, 0.056), bag_col.darkened(0.3), Vector3.ZERO, false)
		_box(bag_arm, Vector3(0.018, 0.10, 0.018), Vector3(0.085, -0.405, 0.056), bag_col.darkened(0.3), Vector3.ZERO, false)

	# ── Tête et visage ────────────────────────────────────────────────────
	head_root = Node3D.new()
	head_root.name = "Head"
	head_root.position = Vector3(0, 1.45, 0)
	rig.add_child(head_root)
	_sph(head_root, 0.33, Vector3.ZERO, skin, Vector3(1.0, 0.95, 0.97), true, true)
	for sx in [-0.325, 0.325]:
		_sph(head_root, 0.075, Vector3(sx, -0.01, 0.0), skin.darkened(0.05), Vector3(0.55, 1.0, 0.75), false)
	# Yeux expressifs (avec reflets et clignement)
	for sx in [-0.118, 0.118]:
		var eye := Node3D.new()
		eye.position = Vector3(sx, 0.035, -0.292)
		head_root.add_child(eye)
		_sph(eye, 0.062, Vector3.ZERO, Color(0.98, 0.98, 0.99), Vector3(0.92, 1.22, 0.38), false)
		_sph(eye, 0.038, Vector3(0.0, 0.0, -0.020), Color(0.09, 0.09, 0.14), Vector3(1.0, 1.15, 0.42), false)
		_sph(eye, 0.012, Vector3(0.014, 0.022, -0.034), Color.WHITE, Vector3.ONE, false)
		_eye_roots.append(eye)
	# Sourcils, nez, bouche, joues
	var brow_col := hair.darkened(0.15)
	_box(head_root, Vector3(0.11, 0.022, 0.026), Vector3(-0.118, 0.135, -0.288), brow_col, Vector3(0, 0, -5), false)
	_box(head_root, Vector3(0.11, 0.022, 0.026), Vector3(0.118, 0.135, -0.288), brow_col, Vector3(0, 0, 5), false)
	_sph(head_root, 0.034, Vector3(0, -0.025, -0.326), skin.darkened(0.08), Vector3(1.0, 0.85, 0.65), false)
	var lip_col := Color(0.58, 0.24, 0.22)
	_box(head_root, Vector3(0.085, 0.024, 0.022), Vector3(0, -0.115, -0.300), lip_col, Vector3.ZERO, false)
	_box(head_root, Vector3(0.026, 0.022, 0.022), Vector3(-0.055, -0.104, -0.297), lip_col, Vector3(0, 0, -28), false)
	_box(head_root, Vector3(0.026, 0.022, 0.022), Vector3(0.055, -0.104, -0.297), lip_col, Vector3(0, 0, 28), false)
	var blush := skin.lerp(Color(1.0, 0.42, 0.36), 0.30)
	for sx in [-0.205, 0.205]:
		_sph(head_root, 0.05, Vector3(sx, -0.03, -0.255), blush, Vector3(1.0, 0.62, 0.28), false)

	# ── Cheveux ───────────────────────────────────────────────────────────
	_build_hair(head_root, hair, hair_id, female)
	if bow:
		_sph(head_root, 0.06, Vector3(-0.17, 0.31, 0.05), accent, Vector3(1.25, 0.72, 0.7), false)
		_sph(head_root, 0.06, Vector3(-0.28, 0.30, 0.05), accent, Vector3(1.1, 0.68, 0.68), false)
		_sph(head_root, 0.04, Vector3(-0.225, 0.31, 0.06), accent.darkened(0.15), Vector3.ONE, false)

	# ── Visage : lunettes et barbe ────────────────────────────────────────
	if glasses > 0:
		_build_glasses(head_root, glasses)
	if beard > 0:
		var moust_col := hair.darkened(0.26)
		_box(head_root, Vector3(0.155, 0.032, 0.03), Vector3(0, -0.073, -0.305), moust_col, Vector3.ZERO, false)
		_sph(head_root, 0.042, Vector3(-0.078, -0.086, -0.292), moust_col, Vector3(0.55, 0.85, 0.7), false)
		_sph(head_root, 0.042, Vector3(0.078, -0.086, -0.292), moust_col, Vector3(0.55, 0.85, 0.7), false)
		if beard == 2:
			# Barbe pleine : placée vers l'avant pour rester visible en vue isométrique.
			_sph(head_root, 0.17, Vector3(0, -0.23, -0.20), hair.darkened(0.30), Vector3(1.0, 0.68, 0.45), false)
			for sx in [-0.285, 0.285]:
				_box(head_root, Vector3(0.05, 0.11, 0.09), Vector3(sx, 0.03, -0.04), hair.darkened(0.22), Vector3.ZERO, false)

	# ── Couvre-chefs et casques ───────────────────────────────────────────
	match hat_mode:
		"hardhat":
			_build_hard_hat(head_root)
		"cap":
			_build_baseball_cap(head_root, hat_color)
		"beanie":
			_build_beanie(head_root, accent)
	if headphones:
		_build_headphones(head_root, accent)
	if headset:
		_build_headset(head_root)

	_build_donut()

func _build_donut() -> void:
	donut = MeshInstance3D.new()
	if _donut_quad == null:
		_donut_quad = QuadMesh.new()
		_donut_quad.size = Vector2(0.78, 0.78)
	donut.mesh = _donut_quad
	# Le matériau reste propre à l'acteur (progression, couleur de remplissage),
	# mais le shader et le quad sont partagés : aucune ressource rechargée par acteur.
	donut_mat = ShaderMaterial.new()
	donut_mat.shader = DONUT_SHADER
	donut_mat.render_priority = 20
	donut.material_override = donut_mat
	donut.position = Vector3(0, DONUT_HEIGHT, 0)
	donut.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	donut.visible = false
	add_child(donut)

func uses_apk_model() -> bool:
	return apk_model != null

func _build_apk_actor(model: Node3D, target_height: float) -> void:
	# Le gérant (costume) est un peu plus grand ; les autres rôles partagent la même échelle.
	# Modèle GLB seul : le rig procédural reste vide et n'est pas construit.
	model.name = "ApkCharacter"
	rig.add_child(model)
	apk_model = model
	_setup_apk_pose()
	_build_apk_face(model, target_height)
	_build_donut()
	set_light_tint(_light_tint)

func _setup_apk_pose() -> void:
	# Le GLB n'a ni squelette ni animation : on remplace son matériau par un shader
	# qui plie les jambes, les bras et la tête autour de pivots fixes. La texture et
	# les couleurs de sommets d'origine sont conservées. En cas d'échec, le GLB garde
	# son matériau et l'animation rigide de repli.
	var mesh_inst: MeshInstance3D = null
	for child in apk_model.find_children("*", "MeshInstance3D", true, false):
		mesh_inst = child as MeshInstance3D
		break
	if mesh_inst == null or mesh_inst.mesh == null or mesh_inst.mesh.get_surface_count() == 0:
		return
	var base := mesh_inst.mesh.surface_get_material(0) as StandardMaterial3D
	if base == null or base.albedo_texture == null:
		return
	if POSE_SHADER == null:
		return
	# Shader préchargé une seule fois ; le matériau reste par acteur car chaque pose et
	# chaque teinte d'ambiance sont des uniforms propres à l'acteur.
	var mat := ShaderMaterial.new()
	mat.shader = POSE_SHADER
	mat.set_shader_parameter("albedo_tex", base.albedo_texture)
	# Hauteurs de pivots proportionnelles au maillage (les 29 GLB utilisés mesurent 1,67 à 1,85 m).
	mat.set_shader_parameter("body_scale", mesh_inst.get_aabb().size.y / 1.70)
	# Masque des pièces de bras dans UV2 : les bras tournent en bloc sans déchirer le buste.
	var weighted := APK.arm_weighted_mesh(mesh_inst.mesh)
	if weighted != null:
		mesh_inst.mesh = weighted
		mat.set_shader_parameter("uv2_mask", 1.0)
	else:
		mat.set_shader_parameter("uv2_mask", 0.0)
	mesh_inst.material_override = mat
	apk_pose_mat = mat
	for key in POSE_KEYS:
		_pose[key] = 0.0
		_pose_target[key] = 0.0
	_pushed_pose.clear()
	_push_pose()

func _push_pose() -> void:
	if apk_pose_mat == null:
		return
	# N'envoie au shader que les paramètres qui changent vraiment : les micro-variations
	# d'idle sous 0,0008 rad sont invisibles et représentaient 12 appels par acteur et par image.
	var head_changed := false
	for key in POSE_KEYS:
		var value: float = float(_pose.get(key, 0.0))
		if not _pushed_pose.has(key) or absf(value - float(_pushed_pose[key])) >= POSE_EPSILON:
			apk_pose_mat.set_shader_parameter(key, value)
			_pushed_pose[key] = value
			if key == "head_pitch" or key == "head_yaw":
				head_changed = true
	if head_changed:
		_update_apk_face_pose()

func set_light_tint(tint: Color) -> void:
	## Teinte d'ambiance (jour/crépuscule/nuit) appliquée au personnage GLB non éclairé.
	_light_tint = tint
	if apk_pose_mat != null:
		apk_pose_mat.set_shader_parameter("light_tint", Vector3(tint.r, tint.g, tint.b))

func _apk_rot_x(p: Vector3, a: float) -> Vector3:
	var c := cos(a)
	var s := sin(a)
	return Vector3(p.x, p.y * c - p.z * s, p.y * s + p.z * c)

func _apk_rot_y(p: Vector3, a: float) -> Vector3:
	var c := cos(a)
	var s := sin(a)
	return Vector3(p.x * c + p.z * s, p.y, -p.x * s + p.z * c)

static func _apk_face_material() -> StandardMaterial3D:
	if _apk_face_mat == null:
		_apk_face_mat = StandardMaterial3D.new()
		_apk_face_mat.vertex_color_use_as_albedo = true
		_apk_face_mat.vertex_color_is_srgb = true
		_apk_face_mat.roughness = 0.78
		_apk_face_mat.metallic = 0.0
	return _apk_face_mat

static func _face_append(verts: PackedVector3Array, normals: PackedVector3Array, colors: PackedColorArray, indices: PackedInt32Array, primitive: PrimitiveMesh, xf: Transform3D, color: Color) -> void:
	var src := primitive.get_mesh_arrays()
	if src.is_empty() or src[Mesh.ARRAY_VERTEX] == null:
		return
	var sv := src[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var sn := src[Mesh.ARRAY_NORMAL] as PackedVector3Array
	var base := verts.size()
	var normal_xf := xf.basis.inverse().transposed()
	for p in sv:
		verts.append(xf * p)
	for n in sn:
		normals.append((normal_xf * n).normalized())
	for i in sv.size():
		colors.append(color)
	if src[Mesh.ARRAY_INDEX] != null:
		var si := src[Mesh.ARRAY_INDEX] as PackedInt32Array
		if not si.is_empty():
			for idx in si:
				indices.append(base + idx)
			return
	for i in sv.size():
		indices.append(base + i)

static func _apk_face_mesh_for(with_mouth: bool, closed_eyes: bool) -> ArrayMesh:
	## Visage entier en un seul maillage (yeux, sourcils, bouche éventuelle), couleurs
	## dans les sommets : un draw call par acteur au lieu de 8 à 11. Le clignement échange
	## le maillage ouvert et le maillage aux yeux écrasés (même matériau, même géométrie).
	var key := "%s|%s" % [str(with_mouth), str(closed_eyes)]
	if _apk_face_cache.has(key):
		return _apk_face_cache[key] as ArrayMesh
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var blink_y := 0.14 if closed_eyes else 1.0
	var white := SphereMesh.new()
	white.radius = 0.038
	white.height = 0.076
	white.radial_segments = 16
	white.rings = 8
	var iris := SphereMesh.new()
	iris.radius = 0.023
	iris.height = 0.046
	iris.radial_segments = 16
	iris.rings = 8
	var glint := SphereMesh.new()
	glint.radius = 0.008
	glint.height = 0.016
	glint.radial_segments = 16
	glint.rings = 8
	var eye_white := Color(0.98, 0.98, 0.99)
	var iris_col := Color(0.09, 0.09, 0.14)
	for side in [-1.0, 1.0]:
		var ex := 0.064 * float(side)
		_face_append(verts, normals, colors, indices, white, Transform3D(Basis.from_scale(Vector3(0.95, 1.12 * blink_y, 0.34)), Vector3(ex, 0.0, 0.0)), eye_white)
		_face_append(verts, normals, colors, indices, iris, Transform3D(Basis.from_scale(Vector3(1.0, 1.12 * blink_y, 0.42)), Vector3(ex, 0.0, -0.011)), iris_col)
		_face_append(verts, normals, colors, indices, glint, Transform3D(Basis.from_scale(Vector3(1.0, blink_y, 1.0)), Vector3(ex + 0.008, 0.012 * blink_y, -0.019)), Color.WHITE)
	var brow := BoxMesh.new()
	brow.size = Vector3(0.072, 0.016, 0.016)
	var brow_col := Color(0.16, 0.11, 0.08)
	var z_axis := Vector3(0.0, 0.0, 1.0)
	_face_append(verts, normals, colors, indices, brow, Transform3D(Basis(z_axis, deg_to_rad(-7.0)), Vector3(-0.064, 0.055, 0.0)), brow_col)
	_face_append(verts, normals, colors, indices, brow, Transform3D(Basis(z_axis, deg_to_rad(7.0)), Vector3(0.064, 0.055, 0.0)), brow_col)
	if with_mouth:
		var lip_col := Color(0.55, 0.24, 0.22)
		var lip := BoxMesh.new()
		lip.size = Vector3(0.058, 0.015, 0.016)
		_face_append(verts, normals, colors, indices, lip, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.090, 0.0)), lip_col)
		var corner := BoxMesh.new()
		corner.size = Vector3(0.022, 0.014, 0.016)
		_face_append(verts, normals, colors, indices, corner, Transform3D(Basis(z_axis, deg_to_rad(-26.0)), Vector3(-0.036, -0.082, 0.0)), lip_col)
		_face_append(verts, normals, colors, indices, corner, Transform3D(Basis(z_axis, deg_to_rad(26.0)), Vector3(0.036, -0.082, 0.0)), lip_col)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	mesh.surface_set_material(0, _apk_face_material())
	_apk_face_cache[key] = mesh
	return mesh

func _build_apk_face(model: Node3D, target_height: float) -> void:
	var source := str(model.get_meta("apk_source", ""))
	if APK_FACE_MASKED.has(source):
		# Casque de soudure peint sur le GLB : pas de visage par-dessus le masque.
		return
	var scale_k := target_height / 1.8
	var anchor: Vector2 = APK_FACE_ANCHORS.get(source, APK_FACE_DEFAULT_ANCHOR)
	var eye_height := target_height * anchor.x
	var front_z := anchor.y * scale_k
	apk_face_root = Node3D.new()
	apk_face_root.name = "ApkFace"
	# Enfant du GLB : le visage suit automatiquement son inclinaison, son lacet et son
	# échelle de corps pendant la marche, le travail et la position assise.
	model.add_child(apk_face_root)
	var with_mouth := not APK_FACE_PAINTED_MOUTH.has(source)
	_apk_face_open_mesh = _apk_face_mesh_for(with_mouth, false)
	_apk_face_closed_mesh = _apk_face_mesh_for(with_mouth, true)
	_face_blink_closed = false
	apk_face_mesh = MeshInstance3D.new()
	apk_face_mesh.name = "FaceMesh"
	apk_face_mesh.mesh = _apk_face_open_mesh
	apk_face_mesh.scale = Vector3.ONE * scale_k
	apk_face_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	apk_face_root.add_child(apk_face_mesh)
	apk_face_root.set_meta("face_base", Vector3(0.0, eye_height, front_z))
	apk_face_root.position = apk_face_root.get_meta("face_base")
	_update_apk_face_pose()

func _update_apk_face_pose() -> void:
	## Le shader plie la tête du GLB autour du cou : le visage rapporté suit la même
	## rotation (lacet puis tangage) pour rester collé au visage du modèle.
	if apk_face_root == null or not is_instance_valid(apk_face_root):
		return
	var h := 1.8
	if apk_model != null and is_instance_valid(apk_model) and apk_model.has_meta("apk_height"):
		h = float(apk_model.get_meta("apk_height"))
	var pivot_y := h * (1.40 / 1.70)
	var yaw := float(_pose.get("head_yaw", 0.0))
	var pitch := float(_pose.get("head_pitch", 0.0))
	var base: Vector3 = apk_face_root.get_meta("face_base", apk_face_root.position)
	# Même poids de tête que character_pose.gdshader : la zone de tête commence à
	# neck_y - 0,03·hs et atteint 1 à neck_y + 0,06·hs (hs = h / 1,70 dans le repère du GLB).
	var band := h / 1.70
	var head_w := smoothstep(pivot_y - 0.03 * band, pivot_y + 0.06 * band, base.y)
	var rel := base - Vector3(0.0, pivot_y, 0.0)
	var moved := _apk_rot_x(_apk_rot_y(rel, yaw), -pitch)
	apk_face_root.position = Vector3(0.0, pivot_y, 0.0) + rel.lerp(moved, head_w)
	apk_face_root.basis = Basis(Vector3.RIGHT, -pitch) * Basis(Vector3.UP, yaw)

func _build_hair(head: Node3D, hair: Color, hair_id: int, is_female: bool) -> void:
	if not is_female and hair_id == 3:
		# Coupe très courte
		_sph(head, 0.332, Vector3(0, 0.145, 0.035), hair, Vector3(1.0, 0.66, 0.985), false, true)
		for sx in [-0.30, 0.30]:
			_box(head, Vector3(0.055, 0.15, 0.09), Vector3(sx, 0.08, -0.06), hair, Vector3.ZERO, false)
		return
	# Casque de cheveux de base (dégage le front et le visage)
	_sph(head, 0.336, Vector3(0, 0.155, 0.06), hair, Vector3(1.01, 0.72, 1.0), false, true)
	# Frange lisse et fine sur le haut du front, avec deux petites mèches latérales
	_sph(head, 0.195, Vector3(0, 0.257, -0.168), hair, Vector3(1.46, 0.34, 0.47), false, true)
	_sph(head, 0.06, Vector3(-0.244, 0.212, -0.13), hair, Vector3(0.8, 0.95, 0.6), false)
	_sph(head, 0.058, Vector3(0.244, 0.215, -0.128), hair, Vector3(0.8, 0.95, 0.6), false)
	if is_female:
		match hair_id:
			0:
				# Cheveux longs dans le dos et mèches encadrant le visage
				_sph(head, 0.34, Vector3(0, -0.16, 0.20), hair, Vector3(0.98, 0.95, 0.46), false, true)
				for sx in [-0.315, 0.315]:
					_cap(head, 0.075, 0.44, Vector3(sx, -0.125, 0.05), hair, Vector3.ZERO, false)
			1:
				# Queue-de-cheval
				_cap(head, 0.095, 0.42, Vector3(0, -0.04, 0.40), hair, Vector3(-25, 0, 0), false)
				_sph(head, 0.075, Vector3(0, 0.12, 0.345), hair.lightened(0.25), Vector3.ONE, false)
			2:
				# Chignon
				_sph(head, 0.145, Vector3(0, 0.345, 0.13), hair, Vector3.ONE, false, true)
				_sph(head, 0.085, Vector3(0, 0.305, 0.045), hair.darkened(0.12), Vector3(1.2, 0.55, 0.8), false)
			3:
				# Couettes
				for sx in [-0.33, 0.33]:
					var rot := Vector3(-8, 0, -16 if sx < 0.0 else 16)
					_cap(head, 0.082, 0.38, Vector3(sx, -0.105, 0.09), hair, rot, false)
					_sph(head, 0.06, Vector3(sx * 0.97, 0.07, 0.09), hair.lightened(0.25), Vector3.ONE, false)
			4:
				# Carré (bob) aux épaules
				_sph(head, 0.325, Vector3(0, -0.05, 0.10), hair, Vector3(1.0, 0.78, 0.72), false, true)
				for sx in [-0.29, 0.29]:
					_sph(head, 0.085, Vector3(sx, -0.10, -0.06), hair, Vector3(0.8, 1.4, 0.7), false)
			_:
				# Coupe courte dégagée avec mèche balayée
				_sph(head, 0.115, Vector3(0.07, 0.29, -0.165), hair, Vector3(1.2, 0.58, 0.68), false)
	else:
		match hair_id:
			0:
				for sx in [-0.295, 0.295]:
					_box(head, Vector3(0.055, 0.16, 0.09), Vector3(sx, 0.09, -0.045), hair, Vector3.ZERO, false)
			1:
				_sph(head, 0.125, Vector3(0.075, 0.31, -0.13), hair, Vector3(1.25, 0.58, 0.72), false)
				for sx in [-0.295, 0.295]:
					_box(head, Vector3(0.055, 0.16, 0.09), Vector3(sx, 0.09, -0.045), hair, Vector3.ZERO, false)
			2:
				# Boucles / afro
				_sph(head, 0.145, Vector3(-0.15, 0.30, 0.02), hair, Vector3.ONE, false)
				_sph(head, 0.15, Vector3(0.15, 0.29, 0.03), hair, Vector3.ONE, false)
				_sph(head, 0.15, Vector3(0.0, 0.335, 0.04), hair, Vector3.ONE, false)
				_sph(head, 0.13, Vector3(-0.20, 0.22, 0.16), hair, Vector3.ONE, false)
				_sph(head, 0.13, Vector3(0.20, 0.21, 0.17), hair, Vector3.ONE, false)
				_sph(head, 0.125, Vector3(0.0, 0.24, 0.26), hair, Vector3.ONE, false)
			3:
				pass
			4:
				# Pointes
				_sph(head, 0.085, Vector3(-0.14, 0.33, -0.03), hair, Vector3(0.8, 1.2, 0.8), false)
				_sph(head, 0.085, Vector3(0.0, 0.37, 0.03), hair, Vector3(0.8, 1.2, 0.8), false)
				_sph(head, 0.085, Vector3(0.14, 0.33, 0.06), hair, Vector3(0.8, 1.2, 0.8), false)
				_sph(head, 0.08, Vector3(0.05, 0.31, 0.16), hair, Vector3(0.8, 1.1, 0.8), false)
			5:
				_sph(head, 0.115, Vector3(-0.06, 0.29, -0.17), hair, Vector3(1.2, 0.55, 0.7), false)
				for sx in [-0.295, 0.295]:
					_box(head, Vector3(0.055, 0.16, 0.09), Vector3(sx, 0.09, -0.045), hair, Vector3.ZERO, false)

func _build_glasses(head: Node3D, kind: int) -> void:
	var frame := Color(0.12, 0.13, 0.17)
	if kind == 2:
		for sx in [-0.118, 0.118]:
			_box(head, Vector3(0.132, 0.108, 0.03), Vector3(sx, 0.035, -0.318), Color(0.08, 0.09, 0.12), Vector3.ZERO, false)
			_box(head, Vector3(0.082, 0.024, 0.014), Vector3(sx - 0.012, 0.052, -0.337), Color(0.45, 0.75, 0.90), Vector3.ZERO, false)
		_box(head, Vector3(0.055, 0.022, 0.03), Vector3(0, 0.075, -0.315), frame, Vector3.ZERO, false)
		return
	for sx in [-0.118, 0.118]:
		_box(head, Vector3(0.14, 0.012, 0.02), Vector3(sx, 0.116, -0.301), frame, Vector3.ZERO, false)
		_box(head, Vector3(0.14, 0.012, 0.02), Vector3(sx, -0.046, -0.301), frame, Vector3.ZERO, false)
		_box(head, Vector3(0.012, 0.15, 0.02), Vector3(sx - 0.062, 0.035, -0.301), frame, Vector3.ZERO, false)
		_box(head, Vector3(0.012, 0.15, 0.02), Vector3(sx + 0.062, 0.035, -0.301), frame, Vector3.ZERO, false)
	_box(head, Vector3(0.046, 0.014, 0.022), Vector3(0, 0.075, -0.303), frame, Vector3.ZERO, false)

func _build_hard_hat(head: Node3D) -> void:
	var shell := Color(0.95, 0.96, 0.93)
	var accent := Color(0.12, 0.40, 0.55)
	_cyl(head, 0.365, 0.365, 0.035, Vector3(0, 0.235, -0.025), shell.darkened(0.08), Vector3.ZERO, true, 22)
	_cyl(head, 0.315, 0.30, 0.11, Vector3(0, 0.295, 0.01), shell, Vector3.ZERO, true, 22)
	_sph(head, 0.28, Vector3(0, 0.345, 0.01), shell, Vector3(1.0, 0.36, 1.0), true, true)
	_cyl(head, 0.322, 0.322, 0.045, Vector3(0, 0.258, 0.01), accent, Vector3.ZERO, false, 22)
	_box(head, Vector3(0.085, 0.035, 0.44), Vector3(0, 0.445, 0.01), shell.lightened(0.25), Vector3.ZERO, false)
	_box(head, Vector3(0.17, 0.10, 0.03), Vector3(0, 0.33, -0.295), accent, Vector3.ZERO, false)
	_box(head, Vector3(0.08, 0.03, 0.02), Vector3(0, 0.33, -0.312), Color(0.95, 0.97, 0.98), Vector3.ZERO, false)

func _build_baseball_cap(head: Node3D, color: Color) -> void:
	_cyl(head, 0.26, 0.30, 0.15, Vector3(0, 0.29, 0.01), color, Vector3.ZERO, true, 22)
	_sph(head, 0.255, Vector3(0, 0.36, 0.01), color, Vector3(1.0, 0.45, 1.0), true, true)
	_box(head, Vector3(0.44, 0.045, 0.28), Vector3(0, 0.225, -0.345), color.darkened(0.12), Vector3(-5, 0, 0), false)
	_box(head, Vector3(0.15, 0.09, 0.025), Vector3(0, 0.315, -0.278), Color(0.96, 0.97, 0.96), Vector3.ZERO, false)
	_sph(head, 0.035, Vector3(0, 0.455, 0.0), color.darkened(0.18), Vector3.ONE, false)

func _build_beanie(head: Node3D, color: Color) -> void:
	_cyl(head, 0.28, 0.315, 0.24, Vector3(0, 0.31, 0.02), color, Vector3.ZERO, true, 22)
	_cyl(head, 0.325, 0.32, 0.085, Vector3(0, 0.235, 0.02), color.lightened(0.14), Vector3.ZERO, false, 22)
	_sph(head, 0.075, Vector3(0, 0.445, 0.02), color.lightened(0.28), Vector3.ONE, true, true)

func _build_headphones(head: Node3D, pad_color: Color) -> void:
	var dark := Color(0.15, 0.16, 0.21)
	for i in 13:
		var ang := deg_to_rad(12.0 + float(i) * 13.0)
		var pos := Vector3(cos(ang) * 0.36, 0.03 + sin(ang) * 0.36, 0.02)
		_box(head, Vector3(0.11, 0.052, 0.075), pos, dark, Vector3(0, 0, rad_to_deg(ang) + 90.0), false)
	for sx in [-0.345, 0.345]:
		_cyl(head, 0.108, 0.108, 0.065, Vector3(sx, 0.015, 0.0), dark, Vector3(0, 0, 90), true, 16)
		_cyl(head, 0.062, 0.062, 0.075, Vector3(sx * 1.025, 0.015, 0.0), pad_color, Vector3(0, 0, 90), false, 14)

func _build_headset(head: Node3D) -> void:
	var dark := Color(0.13, 0.14, 0.18)
	for i in 13:
		var ang := deg_to_rad(12.0 + float(i) * 13.0)
		var pos := Vector3(cos(ang) * 0.35, 0.04 + sin(ang) * 0.35, 0.02)
		_box(head, Vector3(0.095, 0.036, 0.06), pos, dark, Vector3(0, 0, rad_to_deg(ang) + 90.0), false)
	for sx in [-0.34, 0.34]:
		_cyl(head, 0.082, 0.082, 0.05, Vector3(sx, 0.015, 0.0), dark, Vector3(0, 0, 90), false, 14)
	_cyl(head, 0.055, 0.055, 0.06, Vector3(0.352, 0.015, 0.0), Color(0.20, 0.62, 0.82), Vector3(0, 0, 90), false, 12)
	# Micro-casque vers la bouche
	_rod(head, Vector3(0.335, 0.0, -0.02), Vector3(0.29, -0.07, -0.19), 0.017, dark)
	_rod(head, Vector3(0.29, -0.07, -0.19), Vector3(0.185, -0.115, -0.30), 0.017, dark)
	_sph(head, 0.036, Vector3(0.175, -0.118, -0.31), dark, Vector3.ONE, false)

func set_donut(progress: float, color: Color, show: bool) -> void:
	if not show and not _donut_visible:
		return
	_donut_visible = show
	if donut == null:
		return
	donut.visible = show
	if show and donut_mat != null:
		donut_mat.set_shader_parameter("progress", clampf(progress, 0.0, 1.0))
		donut_mat.set_shader_parameter("fill_color", color)

func animate(delta: float, moving: bool, working: bool, seated: bool, speed: float = -1.0) -> void:
	_idle_time += delta
	if moving and not _was_moving:
		_walk_time = 0.0
	_was_moving = moving
	if moving:
		# Cadence calée sur la vitesse réelle : une enjambée complète (deux pas) fait
		# 4 × longueur de jambe × sin(amplitude). Sans vitesse fournie, cadence par défaut.
		if speed > 0.05:
			_stride_amp = clampf(0.48 + 0.075 * speed, 0.50, 0.82)
			_walk_omega = TAU * speed / maxf(0.2, 4.0 * LEG_LENGTH * sin(_stride_amp))
		else:
			_stride_amp = BASE_STRIDE_AMP
			_walk_omega = 10.5
		_walk_time += delta * _walk_omega
	if apk_model != null:
		# Modèle GLB : le shader character_pose plie les membres et la tête ; les pivots
		# procéduraux n'existent pas. Le rig porte le rebond et le roulis.
		_animate_apk(delta, moving, working, seated)
		if donut != null and _donut_visible:
			donut.position.y = DONUT_HEIGHT + (0.16 if seated else 0.0)
		return
	var k := clampf(delta * 10.0, 0.0, 1.0)
	var ky := clampf(delta * 12.0, 0.0, 1.0)
	if moving:
		var s := sin(_walk_time)
		var kw := clampf(delta * 16.0, 0.0, 1.0)
		# Les membres rejoignent le cycle de marche par interpolation : pas de saut depuis
		# la position assise, le travail ou l'attente.
		arm_pivots[0].rotation.x = lerp_angle(arm_pivots[0].rotation.x, s * 0.72, kw)
		arm_pivots[1].rotation.x = lerp_angle(arm_pivots[1].rotation.x, -s * 0.72, kw)
		leg_pivots[0].rotation.x = lerp_angle(leg_pivots[0].rotation.x, -s * 0.70, kw)
		leg_pivots[1].rotation.x = lerp_angle(leg_pivots[1].rotation.x, s * 0.70, kw)
		rig.position.y = lerpf(rig.position.y, absf(s) * 0.05, ky)
		rig.rotation.z = lerp_angle(rig.rotation.z, s * 0.03, k)
		if head_root != null:
			head_root.rotation.x = lerp_angle(head_root.rotation.x, 0.03, k)
			head_root.rotation.z = lerp_angle(head_root.rotation.z, -s * 0.035, k)
	elif seated:
		rig.position.y = lerpf(rig.position.y, -0.15, ky)
		rig.rotation.z = lerp_angle(rig.rotation.z, 0.0, k)
		# Le modèle regarde vers -Z local : une rotation X positive amène jambes et bras vers l'avant.
		for i in leg_pivots.size():
			leg_pivots[i].rotation.x = lerp_angle(leg_pivots[i].rotation.x, 1.18, clampf(delta * 12.0, 0.0, 1.0))
		for i in arm_pivots.size():
			var a := 0.52 + (0.12 if i == 0 else -0.12)
			arm_pivots[i].rotation.x = lerp_angle(arm_pivots[i].rotation.x, a, k)
		if head_root != null:
			head_root.rotation.x = lerp_angle(head_root.rotation.x, 0.04, k)
			head_root.rotation.z = lerp_angle(head_root.rotation.z, 0.03 if int(_seed) % 2 == 0 else -0.03, k * 0.5)
	elif working:
		rig.position.y = lerpf(rig.position.y, sin(_idle_time * 7.0) * 0.018, ky)
		rig.rotation.z = lerp_angle(rig.rotation.z, 0.0, k)
		# Geste de travail : les deux bras oscillent en opposition de phase.
		var t := _idle_time * 8.5 + float(_seed % 5) * 0.35
		var target_arm := 1.12 + sin(t) * 0.22
		var target_arm_b := 1.22 + sin(t + 2.5) * 0.22
		arm_pivots[0].rotation.x = lerp_angle(arm_pivots[0].rotation.x, target_arm, k)
		arm_pivots[1].rotation.x = lerp_angle(arm_pivots[1].rotation.x, target_arm_b, k)
		for p in leg_pivots:
			p.rotation.x = lerp_angle(p.rotation.x, 0.0, k)
		if head_root != null:
			head_root.rotation.x = lerp_angle(head_root.rotation.x, 0.18 + sin(_idle_time * 5.0) * 0.03, k)
			head_root.rotation.z = lerp_angle(head_root.rotation.z, 0.0, k)
	else:
		var breath := sin(_idle_time * 2.1 + float(_seed % 11) * 0.37) * 0.012
		rig.position.y = lerpf(rig.position.y, breath, ky)
		rig.rotation.z = lerp_angle(rig.rotation.z, 0.0, k)
		for p in arm_pivots:
			p.rotation.x = lerp_angle(p.rotation.x, 0.06, clampf(delta * 8.0, 0.0, 1.0))
		for p in leg_pivots:
			p.rotation.x = lerp_angle(p.rotation.x, 0.0, clampf(delta * 8.0, 0.0, 1.0))
		if head_root != null:
			head_root.rotation.x = lerp_angle(head_root.rotation.x, sin(_idle_time * 1.6 + float(_seed % 7)) * 0.03, k)
			head_root.rotation.z = lerp_angle(head_root.rotation.z, sin(_idle_time * 1.1 + float(_seed % 5)) * 0.03, k)
	if donut != null and _donut_visible:
		donut.position.y = DONUT_HEIGHT + (0.16 if seated else 0.0)

func _animate_apk(delta: float, moving: bool, working: bool, seated: bool) -> void:
	# Animation du GLB sans squelette : le shader character_pose plie jambes, bras et tête ;
	# le rig porte le rebond, l'inclinaison, le roulis (virages) et l'écrasement au pas.
	# Les cibles sont écrites dans _pose_target (réutilisé) pour éviter une allocation par image.
	var k := clampf(delta * 14.0, 0.0, 1.0)
	var ky := clampf(delta * 12.0, 0.0, 1.0)
	if not _yaw_init:
		_last_yaw = rotation.y
		_yaw_init = true
	var yaw_delta := wrapf(rotation.y - _last_yaw, -PI, PI)
	_last_yaw = rotation.y
	if delta > 0.0001:
		_yaw_rate = lerpf(_yaw_rate, clampf(yaw_delta / delta, -9.0, 9.0), clampf(delta * 8.0, 0.0, 1.0))
	var bank := clampf(_yaw_rate * 0.022, -0.13, 0.13)
	var seed_f := float(_seed % 9)
	var t := _idle_time
	var body_y := 0.0
	var body_roll := 0.0
	var body_pitch := 0.0
	var body_yaw := 0.0
	var scale_y := 1.0
	if moving:
		var wt := _walk_time
		var s := sin(wt)
		var c := cos(wt)
		var contact := absf(s)
		var amp := _stride_amp
		var knee_amp := 0.30 + 0.22 * amp
		var arm_amp := 0.42 + 0.26 * amp
		# Pas : jambe avant tendue, jambe arrière pliée au genou, bras en opposition.
		_pose_target["hip_left"] = s * amp
		_pose_target["hip_right"] = -s * amp
		_pose_target["knee_left"] = 0.06 + knee_amp * maxf(0.0, -s)
		_pose_target["knee_right"] = 0.06 + knee_amp * maxf(0.0, s)
		_pose_target["arm_left"] = -s * arm_amp
		_pose_target["arm_right"] = s * arm_amp
		_pose_target["elbow_left"] = 0.20 + 0.26 * maxf(0.0, s)
		_pose_target["elbow_right"] = 0.20 + 0.26 * maxf(0.0, -s)
		_pose_target["spread_left"] = 0.05
		_pose_target["spread_right"] = 0.05
		_pose_target["head_pitch"] = 0.05 + 0.025 * sin(wt * 2.0)
		_pose_target["head_yaw"] = 0.0
		# Le corps monte au passage des jambes et s'écrase légèrement au contact.
		body_y = absf(c) * 0.045 - 0.02
		body_roll = s * 0.065 + bank
		body_pitch = -0.10
		body_yaw = s * 0.06
		scale_y = 1.0 - 0.05 * contact + 0.012 * (1.0 - contact)
	elif seated:
		var breathe := sin(t * 1.9 + seed_f * 0.6)
		var fidget := sin(t * 0.7 + seed_f * 1.3)
		# Assis : cuisses vers l'avant, tibias vers le bas, mains posées sur les genoux.
		# Le regard tourne par la tête (head_yaw), le corps reste posé sur la chaise.
		_pose_target["hip_left"] = 1.30
		_pose_target["hip_right"] = 1.30
		_pose_target["knee_left"] = 1.22 + 0.05 * fidget
		_pose_target["knee_right"] = 1.22 - 0.05 * fidget
		_pose_target["arm_left"] = 0.22 + 0.03 * breathe
		_pose_target["arm_right"] = 0.22 - 0.03 * breathe
		_pose_target["elbow_left"] = 0.72
		_pose_target["elbow_right"] = 0.72
		_pose_target["spread_left"] = 0.10
		_pose_target["spread_right"] = 0.10
		_pose_target["head_pitch"] = 0.02 + 0.035 * sin(t * 0.9 + seed_f)
		_pose_target["head_yaw"] = 0.24 * sin(t * 0.6 + seed_f * 0.9)
		body_y = 0.0
		body_roll = 0.010 * fidget + bank * 0.4
		body_pitch = 0.05
		body_yaw = 0.0
		scale_y = 1.0 + 0.008 * breathe
	elif working:
		var wt := t * 8.5 + seed_f * 0.35
		var tap := sin(wt)
		var tap2 := sin(wt * 2.0 + 0.6)
		var tap_b := sin(wt + 2.1)
		# Travail : buste penché, coudes écartés et pliés, les deux mains tapotent en
		# alternance ; le buste et les épaules tournent légèrement pour rester lisibles de dos.
		_pose_target["hip_left"] = 0.05
		_pose_target["hip_right"] = -0.05
		_pose_target["knee_left"] = 0.02
		_pose_target["knee_right"] = 0.02
		_pose_target["arm_left"] = 0.30 + 0.10 * tap
		_pose_target["arm_right"] = 0.36 + 0.10 * tap_b
		_pose_target["elbow_left"] = 0.92 + 0.26 * tap2
		_pose_target["elbow_right"] = 0.84 + 0.26 * sin(wt * 2.0 + 2.4)
		_pose_target["spread_left"] = 0.16 + 0.05 * tap_b
		_pose_target["spread_right"] = 0.16 + 0.05 * tap
		_pose_target["head_pitch"] = 0.22 + 0.04 * sin(wt * 0.5)
		_pose_target["head_yaw"] = 0.06 * sin(wt * 0.5 + 0.4)
		body_y = 0.012 + 0.012 * tap2
		body_roll = 0.035 * tap + bank * 0.5
		body_pitch = -0.11
		body_yaw = 0.09 * sin(wt * 0.5)
		scale_y = 1.0 + 0.014 * sin(wt * 2.0 + 0.6)
	else:
		var breathe := sin(t * 2.1 + seed_f * 0.37)
		var sway := sin(t * 0.8 + seed_f * 0.6)
		var look := sin(t * 0.55 + seed_f * 1.1)
		# Attente : respiration, léger balancement et regard qui tourne (tête seule).
		_pose_target["hip_left"] = 0.0
		_pose_target["hip_right"] = 0.0
		_pose_target["knee_left"] = 0.0
		_pose_target["knee_right"] = 0.0
		_pose_target["arm_left"] = 0.04 + 0.025 * breathe
		_pose_target["arm_right"] = 0.04 - 0.025 * breathe
		_pose_target["elbow_left"] = 0.14 + 0.04 * breathe
		_pose_target["elbow_right"] = 0.14 - 0.04 * breathe
		_pose_target["spread_left"] = 0.06
		_pose_target["spread_right"] = 0.06
		_pose_target["head_pitch"] = 0.03 + 0.02 * sin(t * 0.7 + seed_f * 0.5)
		_pose_target["head_yaw"] = 0.24 * look
		body_y = 0.008 + 0.008 * breathe
		body_roll = 0.02 * sway + bank * 0.5
		body_pitch = 0.0
		body_yaw = 0.0
		scale_y = 1.0 + 0.008 * breathe
	for key in POSE_KEYS:
		var cur: float = float(_pose.get(key, 0.0))
		var goal: float = float(_pose_target.get(key, 0.0))
		_pose[key] = lerpf(cur, goal, k)
	_push_pose()
	rig.position.y = lerpf(rig.position.y, body_y, ky)
	rig.rotation.z = lerp_angle(rig.rotation.z, body_roll, k)
	apk_model.rotation.x = lerp_angle(apk_model.rotation.x, body_pitch, k)
	apk_model.rotation.y = lerp_angle(apk_model.rotation.y, body_yaw, k)
	apk_model.rotation.z = lerp_angle(apk_model.rotation.z, 0.0, k)
	var sxz := 1.0 / sqrt(maxf(scale_y, 0.5))
	apk_model.scale = Vector3(sxz, scale_y, sxz)

func _process(delta: float) -> void:
	_blink_time += delta
	var cycle := fmod(_blink_time + float(_seed % 7) * 0.41, 3.6)
	if apk_face_mesh != null:
		var blinking := cycle < 0.11
		if blinking != _face_blink_closed:
			_face_blink_closed = blinking
			apk_face_mesh.mesh = _apk_face_closed_mesh if blinking else _apk_face_open_mesh
	else:
		var eye_scale := 0.14 if cycle < 0.11 else 1.0
		for eye in _eye_roots:
			if is_instance_valid(eye):
				eye.scale.y = eye_scale
	if donut == null or not donut.visible:
		return
	var cam := get_viewport().get_camera_3d()
	if cam != null:
		donut.global_transform = Transform3D(cam.global_transform.basis, donut.global_position)
