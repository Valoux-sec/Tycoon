class_name CharacterKit
extends RefCounted
## Base de personnages originaux modulaires : corps, tête, visage, cheveux, tenues et
## accessoires sont assemblés à partir de primitives Godot et de palettes partagées.
## Aucun GLB APK n'est chargé. Chaque module est nommé dans l'arbre (Torso, Outfit, Head,
## Face, Hair, HardHat, Backpack, etc.) et listé dans `kit_modules` pour les tests.
## Le personnage regarde vers -Z ; l'animation par pivots est portée par CharacterVisual.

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

static func _sph(parent: Node3D, radius: float, pos: Vector3, color: Color, scale: Vector3 = Vector3.ONE, cast: bool = true, smooth: bool = false, node_name: String = "") -> MeshInstance3D:
	# Segments passés à la fabrique : les maillages mis en cache ne sont jamais mutés ici.
	var mi := PropFactory.sphere(parent, radius, pos, color, scale, null, node_name, 24 if smooth else 16, 12 if smooth else 8)
	return _shake(mi, cast)

static func _cyl(parent: Node3D, r_top: float, r_bottom: float, height: float, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO, cast: bool = true, segments: int = 16, node_name: String = "") -> MeshInstance3D:
	return _shake(PropFactory.cyl(parent, r_top, r_bottom, height, pos, color, rot_deg, null, segments, node_name), cast)

static func _cap(parent: Node3D, radius: float, height: float, pos: Vector3, color: Color, rot_deg: Vector3 = Vector3.ZERO, cast: bool = true, node_name: String = "") -> MeshInstance3D:
	return _shake(PropFactory.capsule(parent, radius, height, pos, color, rot_deg, null, node_name, 16, 6), cast)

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
	actor._eye_roots.clear()
	var modules: Array = ["body", "legs", "torso", "arms", "head", "face"]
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
		hair_id = [0, 1, 3, 4][v % 4] if not p_female else [0, 3, 0, 3][v % 4]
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
		if skirt:
			_cap(leg, 0.068, 0.34, Vector3(0, -0.20, 0), skin, Vector3.ZERO, true, "Leg")
			_cyl(leg, 0.072, 0.072, 0.10, Vector3(0, -0.34, 0), Color(0.95, 0.95, 0.93), Vector3.ZERO, false, 12, "Sock")
		else:
			_cap(leg, 0.086, 0.42, Vector3(0, -0.20, 0), pants, Vector3.ZERO, true, "TrouserLeg")
			_box(leg, Vector3(0.15, 0.05, 0.16), Vector3(0, -0.33, -0.05), pants.darkened(0.14), Vector3.ZERO, false, "Cuff")
		_box(leg, Vector3(0.18, 0.026, 0.36), Vector3(0, -0.498, -0.08), sole_color, Vector3.ZERO, false, "Sole")
		_box(leg, Vector3(0.17, 0.10, 0.27), Vector3(0, -0.438, -0.035), shoe_color, Vector3.ZERO, true, "Shoe")
		_sph(leg, 0.088, Vector3(0, -0.438, -0.175), shoe_color, Vector3(0.93, 0.58, 1.0), true, false, "Toe")
		actor.leg_pivots.append(leg)

	# ── Bassin, ceinture, torse arrondi ───────────────────────────────────
	var torso_root := _module(rig, "Torso")
	if skirt:
		_cyl(torso_root, 0.21, 0.31, 0.30, Vector3(0, 0.56, 0), skirt_color, Vector3.ZERO, true, 18, "Skirt")
	else:
		_sph(torso_root, 0.24, Vector3(0, 0.55, 0), pants, Vector3(0.95, 0.50, 0.72), true, true, "Pelvis")
	_box(torso_root, Vector3(0.44, 0.055, 0.31), Vector3(0, 0.605, 0), belt_color, Vector3.ZERO, false, "Belt")
	_box(torso_root, Vector3(0.075, 0.06, 0.03), Vector3(0, 0.605, -0.158), buckle_color, Vector3.ZERO, false, "Buckle")
	_sph(torso_root, 0.31, Vector3(0, 0.86, 0), torso_color, Vector3(0.93, 0.83, 0.68), true, true, "TorsoMesh")
	# Cou et col
	_cyl(torso_root, 0.105, 0.115, 0.12, Vector3(0, 1.12, 0), skin, Vector3.ZERO, false, 16, "Neck")
	_cyl(torso_root, 0.135, 0.16, 0.062, Vector3(0, 1.09, 0), collar_color, Vector3.ZERO, false, 18, "Collar")

	# ── Détails de tenue ──────────────────────────────────────────────────
	var outfit_root := _module(torso_root, "Outfit")
	if hi_vis:
		var silver := Color(0.90, 0.94, 0.97)
		var band_lo := _cyl(outfit_root, 0.300, 0.300, 0.058, Vector3(0, 0.82, 0), silver, Vector3.ZERO, false, 22, "HiVisBandLow")
		band_lo.scale.z = 0.735
		var band_hi := _cyl(outfit_root, 0.290, 0.290, 0.058, Vector3(0, 0.94, 0), silver, Vector3.ZERO, false, 22, "HiVisBandHigh")
		band_hi.scale.z = 0.735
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
		var apron := Color(0.15, 0.55, 0.38)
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
			var r_lo := _cyl(outfit_root, 0.301, 0.301, 0.055, Vector3(0, 0.80, 0), stripe_color, Vector3.ZERO, false, 22, "StripeLow")
			r_lo.scale.z = 0.73
			var r_hi := _cyl(outfit_root, 0.292, 0.292, 0.055, Vector3(0, 0.92, 0), stripe_color, Vector3.ZERO, false, 22, "StripeHigh")
			r_hi.scale.z = 0.73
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
		var sx := -0.33 if i == 0 else 0.33
		var arm := Node3D.new()
		arm.name = "ArmL" if i == 0 else "ArmR"
		arm.position = Vector3(sx, 1.0, 0.0)
		arm.rotation_degrees.z = -9.0 if i == 0 else 9.0
		rig.add_child(arm)
		if long_sleeves:
			_cap(arm, 0.08, 0.34, Vector3(0, -0.15, 0), arm_color, Vector3.ZERO, true, "SleeveLong")
			_cyl(arm, 0.088, 0.082, 0.045, Vector3(0, -0.285, 0), arm_color.darkened(0.18), Vector3.ZERO, false, 14, "Cuff")
		else:
			_cap(arm, 0.088, 0.21, Vector3(0, -0.065, 0), arm_color, Vector3.ZERO, true, "SleeveShort")
			_cyl(arm, 0.086, 0.086, 0.036, Vector3(0, -0.165, 0), arm_color.darkened(0.16), Vector3.ZERO, false, 14, "SleeveCuff")
			_cap(arm, 0.064, 0.22, Vector3(0, -0.255, 0), skin, Vector3.ZERO, true, "Forearm")
		_sph(arm, 0.078, Vector3(0, -0.395, 0), skin, Vector3.ONE, true, true, "Hand")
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
	head_root.position = Vector3(0, 1.45, 0)
	rig.add_child(head_root)
	actor.head_root = head_root
	_sph(head_root, 0.33, Vector3.ZERO, skin, Vector3(1.0, 0.95, 0.97), true, true, "HeadMesh")
	for sx in [-0.325, 0.325]:
		_sph(head_root, 0.075, Vector3(sx, -0.01, 0.0), skin.darkened(0.05), Vector3(0.55, 1.0, 0.75), false, false, "Ear")
	var face_root := _module(head_root, "Face")
	# Yeux expressifs (avec reflets et clignement)
	var eye_index := 0
	for sx in [-0.118, 0.118]:
		var eye := Node3D.new()
		eye.name = "EyeL" if eye_index == 0 else "EyeR"
		eye.position = Vector3(sx, 0.035, -0.292)
		face_root.add_child(eye)
		_sph(eye, 0.062, Vector3.ZERO, Color(0.98, 0.98, 0.99), Vector3(0.92, 1.22, 0.38), false, false, "EyeWhite")
		_sph(eye, 0.038, Vector3(0.0, 0.0, -0.020), Color(0.09, 0.09, 0.14), Vector3(1.0, 1.15, 0.42), false, false, "Iris")
		_sph(eye, 0.012, Vector3(0.014, 0.022, -0.034), Color.WHITE, Vector3.ONE, false, false, "Glint")
		actor._eye_roots.append(eye)
		eye_index += 1
	# Sourcils, nez, bouche, joues
	var brow_col := hair.darkened(0.15)
	_box(face_root, Vector3(0.11, 0.022, 0.026), Vector3(-0.118, 0.135, -0.288), brow_col, Vector3(0, 0, -5), false, "BrowL")
	_box(face_root, Vector3(0.11, 0.022, 0.026), Vector3(0.118, 0.135, -0.288), brow_col, Vector3(0, 0, 5), false, "BrowR")
	_sph(face_root, 0.034, Vector3(0, -0.025, -0.326), skin.darkened(0.08), Vector3(1.0, 0.85, 0.65), false, false, "Nose")
	var lip_col := Color(0.58, 0.24, 0.22)
	_box(face_root, Vector3(0.085, 0.024, 0.022), Vector3(0, -0.115, -0.300), lip_col, Vector3.ZERO, false, "Mouth")
	_box(face_root, Vector3(0.026, 0.022, 0.022), Vector3(-0.055, -0.104, -0.297), lip_col, Vector3(0, 0, -28), false, "MouthCornerL")
	_box(face_root, Vector3(0.026, 0.022, 0.022), Vector3(0.055, -0.104, -0.297), lip_col, Vector3(0, 0, 28), false, "MouthCornerR")
	var blush := skin.lerp(Color(1.0, 0.42, 0.36), 0.30)
	for sx in [-0.205, 0.205]:
		_sph(face_root, 0.05, Vector3(sx, -0.03, -0.255), blush, Vector3(1.0, 0.62, 0.28), false, false, "Cheek")

	# ── Cheveux ───────────────────────────────────────────────────────────
	var hair_root := _module(head_root, "Hair")
	_build_hair(hair_root, hair, hair_id, p_female)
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

static func _build_hair(head: Node3D, hair: Color, hair_id: int, is_female: bool) -> void:
	if not is_female and hair_id == 3:
		# Coupe très courte
		_sph(head, 0.332, Vector3(0, 0.145, 0.035), hair, Vector3(1.0, 0.66, 0.985), false, true, "HairCap")
		for sx in [-0.30, 0.30]:
			_box(head, Vector3(0.055, 0.15, 0.09), Vector3(sx, 0.08, -0.06), hair, Vector3.ZERO, false, "HairSide")
		return
	# Casque de cheveux de base (dégage le front et le visage)
	_sph(head, 0.336, Vector3(0, 0.155, 0.06), hair, Vector3(1.01, 0.72, 1.0), false, true, "HairCap")
	# Frange lisse et fine sur le haut du front, avec deux petites mèches latérales
	_sph(head, 0.195, Vector3(0, 0.257, -0.168), hair, Vector3(1.46, 0.34, 0.47), false, true, "HairFringe")
	_sph(head, 0.06, Vector3(-0.244, 0.212, -0.13), hair, Vector3(0.8, 0.95, 0.6), false, false, "HairLockL")
	_sph(head, 0.058, Vector3(0.244, 0.215, -0.128), hair, Vector3(0.8, 0.95, 0.6), false, false, "HairLockR")
	if is_female:
		match hair_id:
			0:
				# Cheveux longs dans le dos et mèches encadrant le visage
				_sph(head, 0.34, Vector3(0, -0.16, 0.20), hair, Vector3(0.98, 0.95, 0.46), false, true, "HairBack")
				for sx in [-0.315, 0.315]:
					_cap(head, 0.075, 0.44, Vector3(sx, -0.125, 0.05), hair, Vector3.ZERO, false, "HairStrand")
			1:
				# Queue-de-cheval
				_cap(head, 0.095, 0.42, Vector3(0, -0.04, 0.40), hair, Vector3(-25, 0, 0), false, "Ponytail")
				_sph(head, 0.075, Vector3(0, 0.12, 0.345), hair.lightened(0.25), Vector3.ONE, false, false, "PonytailTie")
			2:
				# Chignon
				_sph(head, 0.145, Vector3(0, 0.345, 0.13), hair, Vector3.ONE, false, true, "Bun")
				_sph(head, 0.085, Vector3(0, 0.305, 0.045), hair.darkened(0.12), Vector3(1.2, 0.55, 0.8), false, false, "BunBase")
			3:
				# Couettes
				for sx in [-0.33, 0.33]:
					var rot := Vector3(-8, 0, -16 if sx < 0.0 else 16)
					_cap(head, 0.082, 0.38, Vector3(sx, -0.105, 0.09), hair, rot, false, "Pigtail")
					_sph(head, 0.06, Vector3(sx * 0.97, 0.07, 0.09), hair.lightened(0.25), Vector3.ONE, false, false, "PigtailTie")
			4:
				# Carré (bob) aux épaules
				_sph(head, 0.325, Vector3(0, -0.05, 0.10), hair, Vector3(1.0, 0.78, 0.72), false, true, "Bob")
				for sx in [-0.29, 0.29]:
					_sph(head, 0.085, Vector3(sx, -0.10, -0.06), hair, Vector3(0.8, 1.4, 0.7), false, false, "BobSide")
			_:
				# Coupe courte dégagée avec mèche balayée
				_sph(head, 0.115, Vector3(0.07, 0.29, -0.165), hair, Vector3(1.2, 0.58, 0.68), false, false, "HairSweep")
	else:
		match hair_id:
			0:
				for sx in [-0.295, 0.295]:
					_box(head, Vector3(0.055, 0.16, 0.09), Vector3(sx, 0.09, -0.045), hair, Vector3.ZERO, false, "HairSide")
			1:
				_sph(head, 0.125, Vector3(0.075, 0.31, -0.13), hair, Vector3(1.25, 0.58, 0.72), false, false, "Quiff")
				for sx in [-0.295, 0.295]:
					_box(head, Vector3(0.055, 0.16, 0.09), Vector3(sx, 0.09, -0.045), hair, Vector3.ZERO, false, "HairSide")
			2:
				# Boucles / afro
				_sph(head, 0.145, Vector3(-0.15, 0.30, 0.02), hair, Vector3.ONE, false, false, "CurlL")
				_sph(head, 0.15, Vector3(0.15, 0.29, 0.03), hair, Vector3.ONE, false, false, "CurlR")
				_sph(head, 0.15, Vector3(0.0, 0.335, 0.04), hair, Vector3.ONE, false, false, "CurlTop")
				_sph(head, 0.13, Vector3(-0.20, 0.22, 0.16), hair, Vector3.ONE, false, false, "CurlBackL")
				_sph(head, 0.13, Vector3(0.20, 0.21, 0.17), hair, Vector3.ONE, false, false, "CurlBackR")
				_sph(head, 0.125, Vector3(0.0, 0.24, 0.26), hair, Vector3.ONE, false, false, "CurlBack")
			3:
				pass
			4:
				# Pointes
				_sph(head, 0.085, Vector3(-0.14, 0.33, -0.03), hair, Vector3(0.8, 1.2, 0.8), false, false, "SpikeL")
				_sph(head, 0.085, Vector3(0.0, 0.37, 0.03), hair, Vector3(0.8, 1.2, 0.8), false, false, "SpikeTop")
				_sph(head, 0.085, Vector3(0.14, 0.33, 0.06), hair, Vector3(0.8, 1.2, 0.8), false, false, "SpikeR")
				_sph(head, 0.08, Vector3(0.05, 0.31, 0.16), hair, Vector3(0.8, 1.1, 0.8), false, false, "SpikeBack")
			5:
				_sph(head, 0.115, Vector3(-0.06, 0.29, -0.17), hair, Vector3(1.2, 0.55, 0.7), false, false, "Fringe")
				for sx in [-0.295, 0.295]:
					_box(head, Vector3(0.055, 0.16, 0.09), Vector3(sx, 0.09, -0.045), hair, Vector3.ZERO, false, "HairSide")

static func _build_glasses(head: Node3D, kind: int) -> void:
	var frame := Color(0.12, 0.13, 0.17)
	if kind == 2:
		for sx in [-0.118, 0.118]:
			_box(head, Vector3(0.132, 0.108, 0.03), Vector3(sx, 0.035, -0.318), Color(0.08, 0.09, 0.12), Vector3.ZERO, false, "ShadeFrame")
			_box(head, Vector3(0.082, 0.024, 0.014), Vector3(sx - 0.012, 0.052, -0.337), Color(0.45, 0.75, 0.90), Vector3.ZERO, false, "ShadeGlint")
		_box(head, Vector3(0.055, 0.022, 0.03), Vector3(0, 0.075, -0.315), frame, Vector3.ZERO, false, "ShadeBridge")
		return
	for sx in [-0.118, 0.118]:
		_box(head, Vector3(0.14, 0.012, 0.02), Vector3(sx, 0.116, -0.301), frame, Vector3.ZERO, false, "GlassesTop")
		_box(head, Vector3(0.14, 0.012, 0.02), Vector3(sx, -0.046, -0.301), frame, Vector3.ZERO, false, "GlassesBottom")
		_box(head, Vector3(0.012, 0.15, 0.02), Vector3(sx - 0.062, 0.035, -0.301), frame, Vector3.ZERO, false, "GlassesSideA")
		_box(head, Vector3(0.012, 0.15, 0.02), Vector3(sx + 0.062, 0.035, -0.301), frame, Vector3.ZERO, false, "GlassesSideB")
	_box(head, Vector3(0.046, 0.014, 0.022), Vector3(0, 0.075, -0.303), frame, Vector3.ZERO, false, "GlassesBridge")

static func _build_hard_hat(head: Node3D) -> void:
	var shell := Color(0.95, 0.96, 0.93)
	var accent := Color(0.12, 0.40, 0.55)
	_cyl(head, 0.365, 0.365, 0.035, Vector3(0, 0.235, -0.025), shell.darkened(0.08), Vector3.ZERO, true, 22, "HardHatBrim")
	_cyl(head, 0.315, 0.30, 0.11, Vector3(0, 0.295, 0.01), shell, Vector3.ZERO, true, 22, "HardHatShell")
	_sph(head, 0.28, Vector3(0, 0.345, 0.01), shell, Vector3(1.0, 0.36, 1.0), true, true, "HardHatDome")
	_cyl(head, 0.322, 0.322, 0.045, Vector3(0, 0.258, 0.01), accent, Vector3.ZERO, false, 22, "HardHatBand")
	_box(head, Vector3(0.085, 0.035, 0.44), Vector3(0, 0.445, 0.01), shell.lightened(0.25), Vector3.ZERO, false, "HardHatRidge")
	_box(head, Vector3(0.17, 0.10, 0.03), Vector3(0, 0.33, -0.295), accent, Vector3.ZERO, false, "HardHatBadge")
	_box(head, Vector3(0.08, 0.03, 0.02), Vector3(0, 0.33, -0.312), Color(0.95, 0.97, 0.98), Vector3.ZERO, false, "HardHatBadgeInset")

static func _build_baseball_cap(head: Node3D, color: Color) -> void:
	_cyl(head, 0.26, 0.30, 0.15, Vector3(0, 0.29, 0.01), color, Vector3.ZERO, true, 22, "CapCrown")
	_sph(head, 0.255, Vector3(0, 0.36, 0.01), color, Vector3(1.0, 0.45, 1.0), true, true, "CapTop")
	_box(head, Vector3(0.44, 0.045, 0.28), Vector3(0, 0.225, -0.345), color.darkened(0.12), Vector3(-5, 0, 0), false, "CapBrim")
	_box(head, Vector3(0.15, 0.09, 0.025), Vector3(0, 0.315, -0.278), Color(0.96, 0.97, 0.96), Vector3.ZERO, false, "CapLogo")
	_sph(head, 0.035, Vector3(0, 0.455, 0.0), color.darkened(0.18), Vector3.ONE, false, false, "CapButton")

static func _build_beanie(head: Node3D, color: Color) -> void:
	_cyl(head, 0.28, 0.315, 0.24, Vector3(0, 0.31, 0.02), color, Vector3.ZERO, true, 22, "BeanieBody")
	_cyl(head, 0.325, 0.32, 0.085, Vector3(0, 0.235, 0.02), color.lightened(0.14), Vector3.ZERO, false, 22, "BeanieCuff")
	_sph(head, 0.075, Vector3(0, 0.445, 0.02), color.lightened(0.28), Vector3.ONE, true, true, "BeaniePom")

static func _build_headphones(head: Node3D, pad_color: Color) -> void:
	var dark := Color(0.15, 0.16, 0.21)
	for i in 13:
		var ang := deg_to_rad(12.0 + float(i) * 13.0)
		var pos := Vector3(cos(ang) * 0.36, 0.03 + sin(ang) * 0.36, 0.02)
		_box(head, Vector3(0.11, 0.052, 0.075), pos, dark, Vector3(0, 0, rad_to_deg(ang) + 90.0), false, "Headband")
	for sx in [-0.345, 0.345]:
		_cyl(head, 0.108, 0.108, 0.065, Vector3(sx, 0.015, 0.0), dark, Vector3(0, 0, 90), true, 16, "HeadphoneCup")
		_cyl(head, 0.062, 0.062, 0.075, Vector3(sx * 1.025, 0.015, 0.0), pad_color, Vector3(0, 0, 90), false, 14, "HeadphonePad")

static func _build_headset(head: Node3D) -> void:
	var dark := Color(0.13, 0.14, 0.18)
	for i in 13:
		var ang := deg_to_rad(12.0 + float(i) * 13.0)
		var pos := Vector3(cos(ang) * 0.35, 0.04 + sin(ang) * 0.35, 0.02)
		_box(head, Vector3(0.095, 0.036, 0.06), pos, dark, Vector3(0, 0, rad_to_deg(ang) + 90.0), false, "HeadsetBand")
	for sx in [-0.34, 0.34]:
		_cyl(head, 0.082, 0.082, 0.05, Vector3(sx, 0.015, 0.0), dark, Vector3(0, 0, 90), false, 14, "HeadsetCup")
	_cyl(head, 0.055, 0.055, 0.06, Vector3(0.352, 0.015, 0.0), Color(0.20, 0.62, 0.82), Vector3(0, 0, 90), false, 12, "HeadsetPad")
	# Micro-casque vers la bouche
	_rod(head, Vector3(0.335, 0.0, -0.02), Vector3(0.29, -0.07, -0.19), 0.017, dark)
	_rod(head, Vector3(0.29, -0.07, -0.19), Vector3(0.185, -0.115, -0.30), 0.017, dark)
	_sph(head, 0.036, Vector3(0.175, -0.118, -0.31), dark, Vector3.ONE, false, false, "HeadsetMic")
