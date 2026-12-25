class_name CharacterKit
extends RefCounted
## Base de personnages originaux modulaires : corps, tête, visage, cheveux, tenues et
## accessoires sont assemblés à partir de maillages à facettes et de palettes partagées.
## Aucun GLB APK n'est chargé. Chaque module est nommé dans l'arbre (Torso, Outfit, Head,
## Face, Hair, HardHat, Backpack, etc.) et listé dans `kit_modules` pour les tests.
## Le personnage regarde vers -Z ; l'animation par pivots est portée par CharacterVisual.

const Facets := preload("res://scripts/faceted_mesh.gd")

const ROLES: Array = ["manager", "tech", "cashier", "customer", "pedestrian"]
const HAIR_STYLES_M: Array = ["side", "quiff", "curly", "buzz", "spikes", "fringe"]
const HAIR_STYLES_F: Array = ["long", "ponytail", "bun", "pigtails", "bob", "short"]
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

static func _pick(palette: Array, seed_value: int, shift: int = 0) -> Color:
	return palette[absi(seed_value * 7 + shift * 13) % palette.size()]

static func _shake(mi: MeshInstance3D, cast: bool) -> MeshInstance3D:
	if not cast:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

static func _box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO, cast: bool = true, node_name: String = "") -> MeshInstance3D:
	return _shake(PropFactory.box(parent, size, pos, color, rot_deg, null, node_name), cast)

static func _shape(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color, scale: Vector3, rot_deg: Vector3, cast: bool, node_name: String) -> MeshInstance3D:
	var part := PropFactory.add_mesh(parent, mesh, pos, color, rot_deg, null, node_name)
	part.scale = scale
	return _shake(part, cast)

static func _sph(parent: Node3D, radius: float, pos: Vector3, color: Color, scale: Vector3 = Vector3.ONE, cast: bool = true, large: bool = false, node_name: String = "") -> MeshInstance3D:
	return _shape(parent, Facets.gem(large), pos, color, scale * radius, Vector3.ZERO, cast, node_name)

static func _cyl(parent: Node3D, r_top: float, r_bottom: float, height: float, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO, cast: bool = true, segments: int = 12, node_name: String = "") -> MeshInstance3D:
	var mesh := Facets.cylinder(r_top / r_bottom, mini(segments, 12))
	return _shape(parent, mesh, pos, color, Vector3(r_bottom, height, r_bottom), rot_deg, cast, node_name)

static func _cap(parent: Node3D, radius: float, height: float, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO, cast: bool = true, node_name: String = "") -> MeshInstance3D:
	return _shape(parent, Facets.sleeve(), pos, color, Vector3(radius, height, radius), rot_deg, cast, node_name)

# Même profil que la veste, avec un léger décalage sur toute la circonférence.
static func _stripes(parent: Node3D, color: Color, prefix: String) -> void:
	var band := Facets.profile("jacket_stripe", [
		Vector4(-0.5, 0.986, 0.991, 0), Vector4(0.5, 1.014, 1.009, 0)
	], 12, 0.76)
	_shape(parent, band, Vector3(0, 0.80, 0), color, Vector3(0.276, 0.054, 0.196), Vector3.ZERO, false, prefix + "Low")
	_shape(parent, band, Vector3(0, 0.92, 0), color, Vector3(0.292, 0.054, 0.203), Vector3.ZERO, false, prefix + "High")

static func _rod(parent: Node3D, a: Vector3, b: Vector3, radius: float, color: Color, cast: bool = false) -> MeshInstance3D:
	var d := b - a
	var length := d.length()
	if length < 0.001:
		return null
	var mi := _cyl(parent, radius, radius, length, (a + b) * 0.5, color, Vector3.ZERO, cast, 8)
	mi.quaternion = Quaternion(Vector3.UP, d / length)
	return mi

static func _module(parent: Node3D, node_name: String) -> Node3D:
	## Nœud conteneur d'un module (aucun transform : les positions restent locales au parent).
	var node := Node3D.new()
	node.name = node_name
	parent.add_child(node)
	return node

static func build(actor, p_style: String, seed_value: int, p_female: bool) -> Array:
	## Assemble le personnage dans actor.rig et renvoie la liste des modules utilisés.
	var v := absi(seed_value)
	var rig: Node3D = actor.rig
	actor.arm_pivots.clear()
	actor.leg_pivots.clear()
	actor.knee_pivots.clear()
	actor._eye_roots.clear()
	var modules: Array = ["body", "legs", "torso", "arms", "head", "face", "knees"]
	var is_tech := p_style == "tech"
	var is_manager := p_style == "manager"
	var is_cashier := p_style == "cashier"
	var is_customer := not is_tech and not is_manager and not is_cashier
	var is_ped := p_style == "pedestrian"

	var skin := _pick(SKIN_PALETTE, v, 1)
	var hair := _pick(HAIR_PALETTE, v, 2)
	var accent := _pick(ACCENT_PALETTE, v, 4)
	var shirt := _pick(SHIRT_PALETTE, v, 0)
	var pants := _pick(PANTS_PALETTE, v, 3)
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
		torso_color = Color(1.0, 0.69, 0.09)
		hi_vis = true
		arm_color = Color(0.075, 0.285, 0.43)
		collar_color = Color(0.16, 0.42, 0.56)
		pants = Color(0.16, 0.21, 0.30)
		shoe_color = Color(0.26, 0.18, 0.11)
		sole_color = Color(0.16, 0.14, 0.12)
		belt_color = Color(0.20, 0.14, 0.09)
		long_sleeves = true
		hat_mode = "hardhat"
		hat_color = Color(0.95, 0.96, 0.93)
		badge = true
		hair_id = [0, 1, 3, 4][v % 4] if not p_female else [0, 3, 0, 3][v % 4]
	elif is_manager:
		# Polo orange du gérant, casquette orange à logo blanc, badge de direction.
		shirt = Color(0.94, 0.39, 0.10)
		torso_color = shirt
		arm_color = shirt
		collar_color = shirt.lightened(0.16)
		pants = Color(0.16, 0.20, 0.30)
		shoe_color = Color(0.22, 0.15, 0.10)
		sole_color = Color(0.18, 0.14, 0.11)
		hat_mode = "cap"
		hat_color = Color(0.97, 0.43, 0.105)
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
		beard = 1 if (not p_female and v % 4 == 1) else 0
		glasses = 1 if (not p_female and v % 5 == 3) else 0
		hair_id = [1, 2, 4, 0][v % 4] if p_female else [0, 1, 3, 4][v % 4]
	else:
		# Clients et piétons : tenues, coiffures et accessoires variés.
		look = v % 5
		hair_id = v % 6
		if look == 1:
			print_color = Color(0.96, 0.96, 0.94)
		elif look == 3:
			# Veste ouverte sur un t-shirt de couleur différente.
			arm_color = accent
			torso_color = accent
			collar_color = accent.darkened(0.2)
		elif look == 4:
			collar_color = shirt.lightened(0.18)
		if p_female and v % 4 == 1:
			skirt = true
			skirt_color = pants.lerp(accent, 0.4)
			shoe_color = Color(0.72, 0.30, 0.38)
		if not p_female and v % 3 == 2:
			beard = 2 if v % 2 == 0 else 1
		if v % 5 == 1 or v % 7 == 4:
			glasses = 1
		if v % 11 == 4:
			glasses = 2
		headphones = is_ped and v % 3 == 0 or (not is_ped and not p_female and v % 13 == 6)
		if not headphones:
			if not p_female and hair_id != 2:
				if v % 7 == 2:
					hat_mode = "cap"
				elif v % 7 == 5:
					hat_mode = "beanie"
			elif p_female and hair_id == 0 and v % 9 == 4:
				hat_mode = "beanie"
			elif p_female and v % 4 == 2 and hair_id != 2:
				bow = true
		backpack = is_ped and v % 2 == 0 or (not is_ped and v % 7 == 3)
		bag = not backpack and (is_ped and v % 3 == 1 or not is_ped and v % 9 == 5)

	if is_tech or is_manager or is_cashier:
		modules.append("outfit:" + p_style)
	else:
		modules.append("outfit:%s:%d" % [p_style, look])
	if hi_vis:
		modules.append("hi_vis")
	if badge:
		modules.append("badge")
	if skirt:
		modules.append("skirt")

	# ── Jambes et chaussures ──────────────────────────────────────────────
	for sx in [-0.135, 0.135]:
		var leg := Node3D.new()
		leg.name = "LegL" if float(sx) < 0.0 else "LegR"
		leg.position = Vector3(sx, 0.52, 0.0)
		rig.add_child(leg)
		var knee := _module(leg, "KneeL" if float(sx) < 0.0 else "KneeR")
		knee.position.y = -0.23
		var radius := 0.068 if skirt else 0.086
		var fabric := skin if skirt else pants
		_cap(leg, radius, 0.33, Vector3(0, -0.135, 0), fabric, Vector3.ZERO, true, "Leg" if skirt else "TrouserLeg")
		_cyl(knee, radius, radius * 0.94, 0.18, Vector3(0, -0.08, 0), fabric, Vector3.ZERO, true, 12, "Shin")
		if skirt:
			_cyl(knee, 0.072, 0.072, 0.10, Vector3(0, -0.11, 0), Color(0.95, 0.95, 0.93), Vector3.ZERO, false, 12, "Sock")
		else:
			_box(knee, Vector3(0.17, 0.05, 0.17), Vector3(0, -0.13, 0), pants.darkened(0.14), Vector3.ZERO, false, "Cuff")
		var sole := Facets.profile("sole", [Vector4(-0.02, 0.095, 0.17, -0.07), Vector4(0.018, 0.101, 0.184, -0.07)], 8, 0.46)
		_shape(knee, sole, Vector3(0, -0.26, 0), sole_color, Vector3.ONE, Vector3.ZERO, false, "Sole")
		var boot := Facets.profile("boot", [
			Vector4(-0.245, 0.101, 0.182, -0.07), Vector4(-0.19, 0.097, 0.172, -0.065),
			Vector4(-0.168, 0.092, 0.135, -0.036), Vector4(-0.135, 0.084, 0.093, 0)
		], 8, 0.5)
		_shape(knee, boot, Vector3.ZERO, shoe_color, Vector3.ONE, Vector3.ZERO, true, "Shoe")
		actor.leg_pivots.append(leg)
		actor.knee_pivots.append(knee)

	# ── Bassin, ceinture, torse arrondi ───────────────────────────────────
	var torso_root := _module(rig, "Torso")
	if skirt:
		_cyl(torso_root, 0.21, 0.31, 0.30, Vector3(0, 0.56, 0), skirt_color, Vector3.ZERO, true, 18, "Skirt")
	else:
		_sph(torso_root, 0.24, Vector3(0, 0.55, 0), pants, Vector3(0.95, 0.50, 0.72), true, true, "Pelvis")
	_box(torso_root, Vector3(0.44, 0.055, 0.31), Vector3(0, 0.605, 0), belt_color, Vector3.ZERO, false, "Belt")
	_box(torso_root, Vector3(0.075, 0.06, 0.03), Vector3(0, 0.605, -0.158), buckle_color, Vector3.ZERO, false, "Buckle")
	var torso := Facets.profile("jacket", [
		Vector4(0.624, 0.235, 0.165, 0), Vector4(0.682, 0.253, 0.181, 0),
		Vector4(0.96, 0.29, 0.198, 0), Vector4(1.035, 0.28, 0.168, 0.004),
		Vector4(1.102, 0.165, 0.142, 0)
	], 12, 0.76)
	_shape(torso_root, torso, Vector3.ZERO, torso_color, Vector3.ONE, Vector3.ZERO, true, "TorsoMesh")
	# Cou et col
	_cyl(torso_root, 0.105, 0.115, 0.12, Vector3(0, 1.12, 0), skin, Vector3.ZERO, false, 16, "Neck")
	_cyl(torso_root, 0.135, 0.16, 0.062, Vector3(0, 1.09, 0), collar_color, Vector3.ZERO, false, 18, "Collar")

	# ── Détails de tenue ──────────────────────────────────────────────────
	var outfit_root := _module(torso_root, "Outfit")
	if hi_vis:
		var silver := Color(0.90, 0.94, 0.97)
		_stripes(outfit_root, silver, "HiVisBand")
		_box(outfit_root, Vector3(0.058, 0.30, 0.03), Vector3(-0.105, 0.88, -0.203), silver, Vector3.ZERO, false, "HiVisStripeL")
		_box(outfit_root, Vector3(0.058, 0.30, 0.03), Vector3(0.105, 0.88, -0.203), silver, Vector3.ZERO, false, "HiVisStripeR")
		# Poche poitrine et ceinture à outils
		_box(outfit_root, Vector3(0.115, 0.085, 0.025), Vector3(0.155, 0.745, -0.192), torso_color.darkened(0.2), Vector3.ZERO, false, "ChestPocket")
		_box(outfit_root, Vector3(0.44, 0.075, 0.335), Vector3(0, 0.63, 0), belt_color, Vector3.ZERO, true, "ToolBelt")
		_box(outfit_root, Vector3(0.14, 0.18, 0.11), Vector3(0.235, 0.56, -0.03), Color(0.62, 0.42, 0.22), Vector3.ZERO, true, "ToolPouch")
		_box(outfit_root, Vector3(0.035, 0.24, 0.035), Vector3(-0.24, 0.545, -0.04), Color(0.82, 0.86, 0.90), Vector3.ZERO, false, "ToolScrewdriver")
		_box(outfit_root, Vector3(0.07, 0.05, 0.045), Vector3(-0.24, 0.665, -0.04), Color(0.82, 0.86, 0.90), Vector3.ZERO, false, "ToolScrewdriverTop")
		_box(outfit_root, Vector3(0.05, 0.09, 0.05), Vector3(-0.24, 0.425, -0.04), Color(0.86, 0.30, 0.24), Vector3.ZERO, false, "ToolHandle")
	elif is_cashier:
		var apron := Color(0.09, 0.545, 0.42)
		var apron_dark := Color(0.10, 0.42, 0.29)
		var apron_root := _module(outfit_root, "Apron")
		_box(apron_root, Vector3(0.38, 0.42, 0.035), Vector3(0, 0.80, -0.194), apron, Vector3.ZERO, true, "ApronFront")
		_box(apron_root, Vector3(0.25, 0.25, 0.03), Vector3(0, 0.995, -0.188), apron, Vector3.ZERO, false, "ApronBib")
		for sx in [-0.085, 0.085]:
			_box(apron_root, Vector3(0.036, 0.16, 0.024), Vector3(sx, 1.065, -0.16), apron, Vector3(-20, 0, 0), false, "ApronStrap")
		_box(apron_root, Vector3(0.49, 0.05, 0.34), Vector3(0, 0.62, 0), apron_dark, Vector3.ZERO, false, "ApronTie")
		_box(apron_root, Vector3(0.19, 0.12, 0.022), Vector3(0, 0.735, -0.214), apron.lightened(0.08), Vector3.ZERO, false, "ApronPocket")
		_box(apron_root, Vector3(0.11, 0.06, 0.02), Vector3(-0.10, 0.965, -0.208), Color(0.98, 0.82, 0.36), Vector3.ZERO, false, "ApronNameTag")
		modules.append("apron")
	elif is_manager:
		_box(outfit_root, Vector3(0.05, 0.22, 0.022), Vector3(0, 0.94, -0.206), collar_color, Vector3.ZERO, false, "PoloPlacket")
		_sph(outfit_root, 0.02, Vector3(0, 0.99, -0.22), Color(0.97, 0.97, 0.95), Vector3.ONE, false, false, "PoloButtonA")
		_sph(outfit_root, 0.02, Vector3(0, 0.915, -0.218), Color(0.97, 0.97, 0.95), Vector3.ONE, false, false, "PoloButtonB")
		# Cordon et badge du gérant
		_box(outfit_root, Vector3(0.028, 0.24, 0.022), Vector3(-0.06, 0.995, -0.202), Color(0.12, 0.20, 0.34), Vector3(0, 0, 14), false, "LanyardL")
		_box(outfit_root, Vector3(0.028, 0.24, 0.022), Vector3(0.06, 0.995, -0.202), Color(0.12, 0.20, 0.34), Vector3(0, 0, -14), false, "LanyardR")
		var manager_badge := _module(outfit_root, "ManagerBadge")
		_box(manager_badge, Vector3(0.13, 0.16, 0.028), Vector3(0, 0.845, -0.212), Color(0.96, 0.97, 0.98), Vector3.ZERO, false, "BadgeCard")
		_box(manager_badge, Vector3(0.085, 0.03, 0.012), Vector3(0, 0.875, -0.23), Color(0.20, 0.45, 0.65), Vector3.ZERO, false, "BadgeStripe")
	elif is_customer:
		if look == 1:
			# Sweat à capuche
			_sph(outfit_root, 0.17, Vector3(0, 1.075, 0.09), torso_color.darkened(0.10), Vector3(1.3, 0.55, 0.85), false, false, "Hood")
			_box(outfit_root, Vector3(0.25, 0.14, 0.03), Vector3(0, 0.73, -0.203), torso_color.darkened(0.10), Vector3.ZERO, false, "HoodiePocket")
			_box(outfit_root, Vector3(0.016, 0.12, 0.018), Vector3(-0.055, 0.965, -0.195), print_color, Vector3.ZERO, false, "HoodieStringL")
			_box(outfit_root, Vector3(0.016, 0.12, 0.018), Vector3(0.055, 0.965, -0.195), print_color, Vector3.ZERO, false, "HoodieStringR")
			_sph(outfit_root, 0.022, Vector3(-0.055, 0.90, -0.20), print_color, Vector3.ONE, false, false, "HoodieTipL")
			_sph(outfit_root, 0.022, Vector3(0.055, 0.90, -0.20), print_color, Vector3.ONE, false, false, "HoodieTipR")
		elif look == 2:
			_stripes(outfit_root, stripe_color, "Stripe")
		elif look == 3:
			_box(outfit_root, Vector3(0.21, 0.42, 0.03), Vector3(0, 0.84, -0.20), shirt, Vector3.ZERO, false, "JacketTee")
			_box(outfit_root, Vector3(0.085, 0.24, 0.035), Vector3(-0.10, 0.995, -0.19), accent.lightened(0.12), Vector3(0, 0, -18), false, "JacketLapelL")
			_box(outfit_root, Vector3(0.085, 0.24, 0.035), Vector3(0.10, 0.995, -0.19), accent.lightened(0.12), Vector3(0, 0, 18), false, "JacketLapelR")
		elif look == 4:
			_box(outfit_root, Vector3(0.06, 0.19, 0.022), Vector3(0, 0.96, -0.204), collar_color, Vector3.ZERO, false, "ShirtPlacket")
			_sph(outfit_root, 0.018, Vector3(0, 1.0, -0.218), Color(0.97, 0.97, 0.95), Vector3.ONE, false, false, "ShirtButtonA")
			_sph(outfit_root, 0.018, Vector3(0, 0.93, -0.216), Color(0.97, 0.97, 0.95), Vector3.ONE, false, false, "ShirtButtonB")
			_box(outfit_root, Vector3(0.075, 0.07, 0.022), Vector3(0.14, 0.99, -0.185), shirt.lightened(0.35), Vector3.ZERO, false, "ShirtPocket")
		else:
			# Petit motif sur le t-shirt
			_box(outfit_root, Vector3(0.16, 0.11, 0.022), Vector3(0, 0.89, -0.204), print_color if shirt.get_luminance() < 0.72 else shirt.darkened(0.35), Vector3.ZERO, false, "TeePrint")

	if badge and hi_vis:
		var badge_root := _module(outfit_root, "Badge")
		_box(badge_root, Vector3(0.11, 0.085, 0.025), Vector3(-0.15, 0.975, -0.213), Color(0.96, 0.97, 0.98), Vector3.ZERO, false, "BadgeCard")
		_box(badge_root, Vector3(0.06, 0.022, 0.012), Vector3(-0.15, 0.99, -0.23), Color(0.20, 0.45, 0.65), Vector3.ZERO, false, "BadgeStripe")

	if backpack:
		var pack_root := _module(rig, "Backpack")
		var pack_col := accent if not (is_customer and look == 3) else shirt
		_sph(pack_root, 0.27, Vector3(0, 0.88, 0.255), pack_col, Vector3(0.72, 0.82, 0.52), true, true, "PackBody")
		_box(pack_root, Vector3(0.25, 0.16, 0.055), Vector3(0, 0.80, 0.405), pack_col.darkened(0.16), Vector3.ZERO, true, "PackPocket")
		_box(pack_root, Vector3(0.06, 0.06, 0.08), Vector3(0, 1.075, 0.25), pack_col.darkened(0.25), Vector3.ZERO, true, "PackHandle")
		_box(pack_root, Vector3(0.055, 0.40, 0.03), Vector3(-0.16, 0.94, -0.183), pack_col.darkened(0.12), Vector3.ZERO, false, "PackStrapL")
		_box(pack_root, Vector3(0.055, 0.40, 0.03), Vector3(0.16, 0.94, -0.183), pack_col.darkened(0.12), Vector3.ZERO, false, "PackStrapR")
		modules.append("backpack")

	# ── Bras ──────────────────────────────────────────────────────────────
	for i in 2:
		var sx := -0.305 if i == 0 else 0.305
		var arm := Node3D.new()
		arm.name = "ArmL" if i == 0 else "ArmR"
		arm.position = Vector3(sx, 0.984, 0.0)
		arm.rotation_degrees.z = -7.5 if i == 0 else 7.5
		rig.add_child(arm)
		if long_sleeves:
			_cap(arm, 0.096, 0.402, Vector3(0, -0.11, 0), arm_color, Vector3.ZERO, true, "SleeveLong")
			_cyl(arm, 0.088, 0.082, 0.045, Vector3(0, -0.285, 0), arm_color.darkened(0.18), Vector3.ZERO, false, 14, "Cuff")
		else:
			_cap(arm, 0.10, 0.267, Vector3(0, -0.042, 0), arm_color, Vector3.ZERO, true, "SleeveShort")
			_cyl(arm, 0.086, 0.086, 0.036, Vector3(0, -0.165, 0), arm_color.darkened(0.16), Vector3.ZERO, false, 14, "SleeveCuff")
			_cap(arm, 0.072, 0.215, Vector3(0, -0.247, 0), skin, Vector3.ZERO, true, "Forearm")
		_sph(arm, 0.084, Vector3(0, -0.371, -0.015), skin, Vector3(0.95, 1.13, 1.0), true, false, "Hand")
		actor.arm_pivots.append(arm)
	if bag:
		var bag_root := _module(actor.arm_pivots[1], "Bag")
		var bag_col := accent if accent.get_luminance() < 0.6 else Color(0.90, 0.55, 0.24)
		_box(bag_root, Vector3(0.22, 0.26, 0.11), Vector3(0.02, -0.535, 0.0), bag_col, Vector3.ZERO, true, "BagBody")
		_box(bag_root, Vector3(0.23, 0.05, 0.12), Vector3(0.02, -0.42, 0.0), bag_col.darkened(0.18), Vector3.ZERO, false, "BagFlap")
		_box(bag_root, Vector3(0.018, 0.10, 0.018), Vector3(-0.045, -0.405, 0.056), bag_col.darkened(0.3), Vector3.ZERO, false, "BagHandleL")
		_box(bag_root, Vector3(0.018, 0.10, 0.018), Vector3(0.085, -0.405, 0.056), bag_col.darkened(0.3), Vector3.ZERO, false, "BagHandleR")
		modules.append("bag")

	# ── Tête et visage ────────────────────────────────────────────────────
	var head_root := Node3D.new()
	head_root.name = "Head"
	head_root.position = Vector3(0, 1.448, -0.012)
	rig.add_child(head_root)
	actor.head_root = head_root
	var head := Facets.profile("head", [
		Vector4(-0.304, 0.137, 0.147, -0.018), Vector4(-0.265, 0.234, 0.218, -0.018),
		Vector4(-0.16, 0.309, 0.278, -0.012), Vector4(-0.072, 0.34, 0.30, 0),
		Vector4(0.138, 0.347, 0.303, 0), Vector4(0.22, 0.296, 0.257, 0.001),
		Vector4(0.289, 0.205, 0.182, 0.015),
	], 12, 0.64)
	_shape(head_root, head, Vector3.ZERO, skin, Vector3.ONE, Vector3.ZERO, true, "HeadMesh")
	for sx in [-0.338, 0.338]:
		_sph(head_root, 0.068, Vector3(sx, -0.038, -0.01), skin.darkened(0.055), Vector3(0.62, 1.2, 0.84), false, false, "Ear")
	var face_root := _module(head_root, "Face")
	# Deux pivots indépendants conservent le clignement des yeux.
	var ink := Color(0.058, 0.073, 0.118)
	var brow_col := hair.lerp(Color(0.095, 0.07, 0.06), 0.55)
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		var eye := _module(face_root, "EyeL" if i == 0 else "EyeR")
		eye.position = Vector3(side * 0.122, 0.025, -0.302)
		_sph(eye, 0.051, Vector3.ZERO, Color(0.98, 0.97, 0.92), Vector3(1.0, 1.27, 0.24), false, false, "EyeWhite")
		_sph(eye, 0.041, Vector3(-side * 0.002, 0.004, -0.012), ink, Vector3(0.96, 1.36, 0.30), false, false, "Iris")
		_sph(eye, 0.012, Vector3(0.012, 0.025, -0.025), Color.WHITE, Vector3.ONE, false, false, "Glint")
		actor._eye_roots.append(eye)
		_box(face_root, Vector3(0.094, 0.021, 0.024), Vector3(side * 0.122, 0.122, -0.296), brow_col, Vector3(0, -side * 10, -side * 7), false, "BrowL" if i == 0 else "BrowR")
		var blush := skin.lerp(Color(0.98, 0.345, 0.23), 0.24)
		var cheek := _sph(face_root, 0.047, Vector3(side * 0.206, -0.05, -0.266), blush, Vector3(1.18, 0.43, 0.14), false, false, "Cheek")
		cheek.rotation_degrees.y = -side * 32.0
	_sph(face_root, 0.036, Vector3(0, -0.043, -0.307), skin.darkened(0.07), Vector3(1.0, 0.80, 0.89), false, false, "Nose")
	var lip_col := Color(0.34, 0.105, 0.09)
	_box(face_root, Vector3(0.085, 0.014, 0.015), Vector3(0, -0.133, -0.295), lip_col, Vector3.ZERO, false, "Mouth")
	for side in [-1, 1]:
		_box(face_root, Vector3(0.037, 0.014, 0.014), Vector3(side * 0.055, -0.122, -0.296), lip_col, Vector3(0, 0, side * 32), false, "MouthCorner")

	# ── Cheveux ───────────────────────────────────────────────────────────
	var hair_root := _module(head_root, "Hair")
	_build_hair(hair_root, hair, hair_id, p_female, hat_mode != "")
	modules.append("hair:" + (HAIR_STYLES_F[hair_id % 6] if p_female else HAIR_STYLES_M[hair_id % 6]))
	var bow_root: Node3D = null
	if bow:
		bow_root = _module(head_root, "Bow")
		_sph(bow_root, 0.06, Vector3(-0.17, 0.31, 0.05), accent, Vector3(1.25, 0.72, 0.7), false, false, "BowWingA")
		_sph(bow_root, 0.06, Vector3(-0.28, 0.30, 0.05), accent, Vector3(1.1, 0.68, 0.68), false, false, "BowWingB")
		_sph(bow_root, 0.04, Vector3(-0.225, 0.31, 0.06), accent.darkened(0.15), Vector3.ONE, false, false, "BowKnot")
		modules.append("bow")

	# ── Visage : lunettes et barbe ────────────────────────────────────────
	if glasses > 0:
		var glasses_root := _module(head_root, "Glasses")
		_build_glasses(glasses_root, glasses)
		modules.append("glasses:%d" % glasses)
	if beard > 0:
		var beard_root := _module(head_root, "Beard")
		var moust_col := hair.darkened(0.26)
		_box(beard_root, Vector3(0.155, 0.032, 0.03), Vector3(0, -0.073, -0.305), moust_col, Vector3.ZERO, false, "Moustache")
		_sph(beard_root, 0.042, Vector3(-0.078, -0.086, -0.292), moust_col, Vector3(0.55, 0.85, 0.7), false, false, "MoustacheL")
		_sph(beard_root, 0.042, Vector3(0.078, -0.086, -0.292), moust_col, Vector3(0.55, 0.85, 0.7), false, false, "MoustacheR")
		if beard == 2:
			# Barbe pleine : placée vers l'avant pour rester visible en vue isométrique.
			_sph(beard_root, 0.17, Vector3(0, -0.23, -0.20), hair.darkened(0.30), Vector3(1.0, 0.68, 0.45), false, false, "FullBeard")
			for sx in [-0.285, 0.285]:
				_box(beard_root, Vector3(0.05, 0.11, 0.09), Vector3(sx, 0.03, -0.04), hair.darkened(0.22), Vector3.ZERO, false, "Sideburn")
		modules.append("beard:%d" % beard)

	# ── Couvre-chefs et casques ───────────────────────────────────────────
	match hat_mode:
		"hardhat":
			var hat_root := _module(head_root, "HardHat")
			_build_hard_hat(hat_root)
			modules.append("hat:hardhat")
		"cap":
			var cap_root := _module(head_root, "Cap")
			_build_baseball_cap(cap_root, hat_color)
			modules.append("hat:cap")
		"beanie":
			var beanie_root := _module(head_root, "Beanie")
			_build_beanie(beanie_root, accent)
			modules.append("hat:beanie")
	if headphones:
		var hp_root := _module(head_root, "Headphones")
		_build_headphones(hp_root, accent)
		modules.append("headphones")
	if headset:
		var headset_root := _module(head_root, "Headset")
		_build_headset(headset_root)
		modules.append("headset")

	return modules

static func _lock(parent: Node3D, pos: Vector3, size: Vector3, roll: float, color: Color, node_name: String) -> void:
	# La pointe se trouve en bas du volume local. On oriente chaque mèche
	# indépendamment, y compris vers le haut pour les coupes en pointes.
	var mesh := Facets.profile("lock", [
		Vector4(-0.54, 0.075, 0.07, -0.10), Vector4(-0.17, 0.43, 0.40, -0.05),
		Vector4(0.18, 0.53, 0.53, 0), Vector4(0.43, 0.29, 0.32, 0.06)
	], 6)
	_shape(parent, mesh, pos, color, size, Vector3(0, 0, roll), false, node_name)

static func _build_hair(head: Node3D, hair: Color, hair_id: int, is_female: bool, under_hat: bool) -> void:
	var shadow := hair.darkened(0.16)
	var highlight := hair.lightened(0.075)
	var hair_cap := Facets.profile("hair", [
		Vector4(0.007, 0.355, 0.321, 0.013), Vector4(0.158, 0.37, 0.355, 0.012),
		Vector4(0.28, 0.31, 0.285, 0.036), Vector4(0.364, 0.193, 0.184, 0.036)
	], 12, 0.69, 0.18)
	_shape(head, hair_cap, Vector3.ZERO, hair, Vector3(1, 0.91 if under_hat else 1.0, 1), Vector3.ZERO, true, "HairCap")
	for side in [-1, 1]:
		_lock(head, Vector3(side * 0.317, 0.093, -0.125), Vector3(0.089, 0.29, 0.14), -side * 5, shadow, "Temple")
	if is_female:
		match hair_id:
			0, 4:
				var long_hair := hair_id == 0
				var length := 0.59 if long_hair else 0.39
				var back := Facets.profile("hair_back", [
					Vector4(-1, 0.285, 0.107, 0.208), Vector4(-0.76, 0.361, 0.15, 0.205),
					Vector4(-0.28, 0.368, 0.174, 0.22), Vector4(0, 0.317, 0.146, 0.17)
				], 10, 0.68)
				_shape(head, back, Vector3(0, 0.145, 0), shadow, Vector3(1, length, 1), Vector3.ZERO, true, "HairBack" if long_hair else "Bob")
				for side in [-1, 1]:
					_lock(head, Vector3(side * 0.335, 0.15 - length * 0.47, -0.044), Vector3(0.142, length, 0.23), side * 4.0, hair, "HairStrand")
			1:
				_lock(head, Vector3(0, -0.035, 0.389), Vector3(0.253, 0.52, 0.22), -12.0, hair, "Ponytail")
				_sph(head, 0.079, Vector3(0.03, 0.16, 0.348), highlight, Vector3.ONE, false, false, "PonytailTie")
			2:
				_sph(head, 0.155, Vector3(0, 0.37, 0.16), hair, Vector3(1.05, 0.90, 1.08), true, false, "Bun")
				_cyl(head, 0.12, 0.13, 0.046, Vector3(0, 0.31, 0.145), shadow, Vector3.ZERO, false, 10, "BunBase")
			3:
				for side in [-1, 1]:
					_lock(head, Vector3(side * 0.368, -0.118, 0.106), Vector3(0.19, 0.415, 0.204), side * 14, hair, "Pigtail")
					_sph(head, 0.067, Vector3(side * 0.335, 0.05, 0.11), highlight, Vector3.ONE, false, false, "PigtailTie")
	if under_hat or (not is_female and hair_id == 3):
		return
	if not is_female and hair_id == 2:
		for i in 8:
			var angle := TAU * float(i) / 8.0
			_sph(head, 0.14, Vector3(0.244 * sin(angle), 0.265, 0.228 * cos(angle)), hair if i % 2 == 0 else highlight, Vector3.ONE, false, false, "Curl")
		_sph(head, 0.205, Vector3(0.02, 0.296, 0.032), hair, Vector3(1.0, 0.82, 1.0), false, false, "CurlTop")
	elif not is_female and hair_id == 4:
		for i in 5:
			_lock(head, Vector3(0.116 * (i - 2), 0.306 + 0.035 * (i % 2), -0.078), Vector3(0.23, 0.31, 0.29), 190 - i * 10, hair if i % 2 == 0 else highlight, "Spike")
	else:
		var sweep := -1.0 if hair_id == 5 else 1.0
		var quiff := not is_female and hair_id == 1
		_lock(head, Vector3(-sweep * 0.101, 0.265, -0.247), Vector3(0.218, 0.458, 0.216), -sweep * 63.0, hair, "HairSweep")
		_lock(head, Vector3(sweep * 0.193, 0.212, -0.227), Vector3(0.16, 0.27, 0.18), sweep * 38, shadow, "HairFringe")
		_lock(head, Vector3(-sweep * 0.042, 0.336, -0.132), Vector3(0.235 if quiff else 0.168, 0.48, 0.31), -sweep * (57.0 if quiff else 81.0), highlight, "Quiff" if quiff else "HairTop")

static func _build_glasses(head: Node3D, kind: int) -> void:
	var frame := Color(0.12, 0.13, 0.17)
	for side in [-1, 1]:
		_rod(head, Vector3(side * 0.18, 0.068, -0.326), Vector3(side * 0.35, 0.018, -0.012), 0.009, frame)
	if kind == 2:
		for sx in [-0.118, 0.118]:
			_box(head, Vector3(0.132, 0.108, 0.03), Vector3(sx, 0.024, -0.336), Color(0.08, 0.09, 0.12), Vector3.ZERO, false, "ShadeFrame")
			_box(head, Vector3(0.082, 0.024, 0.014), Vector3(sx - 0.012, 0.045, -0.355), Color(0.45, 0.75, 0.90), Vector3.ZERO, false, "ShadeGlint")
		_box(head, Vector3(0.116, 0.022, 0.03), Vector3(0, 0.063, -0.334), frame, Vector3.ZERO, false, "ShadeBridge")
		return
	for sx in [-0.118, 0.118]:
		_box(head, Vector3(0.14, 0.012, 0.02), Vector3(sx, 0.107, -0.326), frame, Vector3.ZERO, false, "GlassesTop")
		_box(head, Vector3(0.14, 0.012, 0.02), Vector3(sx, -0.053, -0.326), frame, Vector3.ZERO, false, "GlassesBottom")
		_box(head, Vector3(0.012, 0.15, 0.02), Vector3(sx - 0.062, 0.026, -0.326), frame, Vector3.ZERO, false, "GlassesSideA")
		_box(head, Vector3(0.012, 0.15, 0.02), Vector3(sx + 0.062, 0.026, -0.326), frame, Vector3.ZERO, false, "GlassesSideB")
	_box(head, Vector3(0.112, 0.014, 0.022), Vector3(0, 0.059, -0.325), frame, Vector3.ZERO, false, "GlassesBridge")

static func _build_hard_hat(head: Node3D) -> void:
	head.position.y = 0.015
	head.rotation.x = 0.095
	var shell := Color(0.875, 0.92, 0.955)
	var accent := Color(0.075, 0.315, 0.465)
	var dome := Facets.profile("helmet", [
		Vector4(0.182, 0.397, 0.385, 0), Vector4(0.291, 0.389, 0.366, 0),
		Vector4(0.394, 0.327, 0.318, 0), Vector4(0.462, 0.217, 0.228, 0)
	], 12, 0.87)
	_shape(head, dome, Vector3.ZERO, shell, Vector3.ONE, Vector3.ZERO, true, "HardHatDome")
	var brim := _cyl(head, 0.418, 0.425, 0.039, Vector3(0, 0.190, -0.012), shell.darkened(0.10), Vector3.ZERO, true, 12, "HardHatBrim")
	brim.scale.z *= 0.96
	_cyl(head, 0.40, 0.405, 0.046, Vector3(0, 0.225, 0), accent, Vector3.ZERO, false, 12, "HardHatBand")
	_box(head, Vector3(0.071, 0.041, 0.35), Vector3(0, 0.465, 0), shell, Vector3.ZERO, true, "HardHatRidge")
	_box(head, Vector3(0.15, 0.097, 0.028), Vector3(0, 0.302, -0.358), accent, Vector3(-22, 0, 0), false, "HardHatBadge")
	_box(head, Vector3(0.074, 0.024, 0.02), Vector3(0, 0.302, -0.377), Color.WHITE, Vector3(-22, 0, 0), false, "HardHatBadgeInset")

static func _build_baseball_cap(head: Node3D, color: Color) -> void:
	head.position.y = 0.017
	head.rotation.x = 0.105
	var cap := Facets.profile("cap", [
		Vector4(0.169, 0.388, 0.365, 0), Vector4(0.307, 0.369, 0.343, 0),
		Vector4(0.412, 0.255, 0.229, 0), Vector4(0.455, 0.082, 0.085, 0)
	], 12, 0.88)
	_shape(head, cap, Vector3.ZERO, color, Vector3.ONE, Vector3.ZERO, true, "CapCrown")
	var visor := _cyl(head, 0.292, 0.292, 0.039, Vector3(0, 0.193, -0.302), color.darkened(0.22), Vector3(4, 0, 0), false, 10, "CapBrim")
	visor.scale.z *= 0.52
	_box(head, Vector3(0.14, 0.084, 0.027), Vector3(0, 0.282, -0.347), Color(0.97, 0.96, 0.89), Vector3(-12, 0, 0), false, "CapLogo")
	_sph(head, 0.041, Vector3(0, 0.459, 0), color.darkened(0.20), Vector3(1, 0.58, 1), false, false, "CapButton")

static func _build_beanie(head: Node3D, color: Color) -> void:
	var crown := Facets.profile("beanie", [
		Vector4(0.178, 0.39, 0.377, 0), Vector4(0.332, 0.366, 0.347, 0),
		Vector4(0.43, 0.244, 0.25, 0), Vector4(0.48, 0.093, 0.12, 0)
	], 12)
	_shape(head, crown, Vector3.ZERO, color, Vector3.ONE, Vector3.ZERO, true, "BeanieBody")
	_cyl(head, 0.397, 0.4, 0.083, Vector3(0, 0.20, 0), color.lightened(0.15), Vector3.ZERO, false, 12, "BeanieCuff")
	_sph(head, 0.082, Vector3(0, 0.493, 0.015), color.lightened(0.28), Vector3.ONE, true, false, "BeaniePom")

static func _build_headphones(head: Node3D, pad_color: Color) -> void:
	var dark := Color(0.15, 0.16, 0.21)
	_shape(head, Facets.headband(), Vector3(0, 0.015, 0), dark, Vector3(0.36, 0.407, 0.04), Vector3.ZERO, false, "Headband")
	for sx in [-0.345, 0.345]:
		_cyl(head, 0.108, 0.108, 0.065, Vector3(sx, 0.015, 0.0), dark, Vector3(0, 0, 90), true, 16, "HeadphoneCup")
		_cyl(head, 0.062, 0.062, 0.075, Vector3(sx * 1.025, 0.015, 0.0), pad_color, Vector3(0, 0, 90), false, 14, "HeadphonePad")

static func _build_headset(head: Node3D) -> void:
	var dark := Color(0.13, 0.14, 0.18)
	_shape(head, Facets.headband(), Vector3(0, 0.015, 0), dark, Vector3(0.352, 0.40, 0.033), Vector3.ZERO, false, "HeadsetBand")
	for sx in [-0.34, 0.34]:
		_cyl(head, 0.082, 0.082, 0.05, Vector3(sx, 0.015, 0.0), dark, Vector3(0, 0, 90), false, 14, "HeadsetCup")
	_cyl(head, 0.055, 0.055, 0.06, Vector3(0.352, 0.015, 0.0), Color(0.20, 0.62, 0.82), Vector3(0, 0, 90), false, 12, "HeadsetPad")
	# Micro-casque vers la bouche
	_rod(head, Vector3(0.35, 0.0, -0.02), Vector3(0.324, -0.066, -0.23), 0.017, dark)
	_rod(head, Vector3(0.324, -0.066, -0.23), Vector3(0.185, -0.115, -0.30), 0.017, dark)
	_sph(head, 0.036, Vector3(0.175, -0.118, -0.31), dark, Vector3.ONE, false, false, "HeadsetMic")
