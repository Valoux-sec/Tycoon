class_name ApkAssetLibrary
extends RefCounted
## Accès centralisé aux assets des APK (Prison Empire Tycoon / Lumber Inc) pour le jeu principal.
## Les ressources importées sont chargées à la demande puis mises en cache. En cas de fichier
## absent ou illisible, les fonctions renvoient null : l'appelant garde son repli procédural.

const PRISON_ROOT := "res://assets/apk/prison_empire/"
const MODELS_DIR := "res://assets/apk/prison_empire/models/"

## Icônes du HUD : clé HudGlyph -> [chemin relatif, teinté par la couleur demandée].
## Les icônes déjà colorées (billets, étoile dorée, badge, éclair, coffre) restent telles quelles ;
## les silhouettes blanches (personnes, engrenage, coche) reprennent la couleur du bloc HUD.
const ICONS := {
	"coin": ["ui/sprites/icon_money_3.png", false],
	"star": ["ui/sprites/star_icon_completed.png", false],
	"level": ["ui/sprites/icon_badge_RANK_A.png", false],
	"people": ["ui/sprites/icon_people.png", true],
	"bolt": ["ui/sprites/icon_section_boosts.png", false],
	"gear": ["ui/sprites/icon_settings.png", true],
	"gift": ["ui/sprites/icon_vip.png", false],
	"check": ["ui/sprites/icon_hired_check.png", true],
}

## Autres sprites d'interface (fonds de bouton, tuiles).
const SPRITES := {
	"button_dark_blue": "ui/sprites/button_dark_blue.png",
}

## Personnages GLB par rôle (modèles low-poly de Prison Empire Tycoon, ~400 à 1 100 triangles).
const CUSTOMERS_M := [
	"ch_prisoner_man_mid_01_redeemed", "ch_prisoner_man_mid_05_redeemed",
	"ch_prisoner_man_mid_10_redeemed", "ch_prisoner_man_mid_12_redeemed",
	"ch_P08_prisoner_man_02_Thin_redeemed", "ch_PE00_prisoner_13_strong_redeemd",
]
const CUSTOMERS_F := [
	"ch_P08_prisoner_woman_01_Thin_redeemed", "ch_P08_prisoner_woman_02_Thin_redeemed",
	"ch_P08_prisoner_woman_03_Strong_redeemed", "ch_P08_prisoner_woman_04_Strong_redeemed",
	"ch_P08_prisoner_woman_05_fat_redeemed", "ch_P08_prisoner_woman_06_fat_redeemed",
]
const CHARACTERS := {
	"manager": ["ch_alcaide_01"],
	"tech": ["ch_workshop_manager_01", "ch_workshop_manager_03", "ch_worker_thin", "ch_worker_strong", "ch_builder_01", "ch_builder_new_03"],
	"tech_f": ["ch_workshop_manager_02", "ch_workshop_manager_04", "ch_builder_03", "ch_worker_fat"],
	"cashier": ["ch_social_assistant_02", "ch_social_assistant_03", "ch_social_assistant_05"],
	"cashier_f": ["ch_manager_assistant_manager", "ch_social_assistant_01", "ch_social_assistant_04"],
	"customer": CUSTOMERS_M,
	"customer_f": CUSTOMERS_F,
	"pedestrian": CUSTOMERS_M,
	"pedestrian_f": CUSTOMERS_F,
}

static var _icon_cache: Dictionary = {}
static var _sprite_cache: Dictionary = {}
static var _scene_cache: Dictionary = {}
static var _missing: Dictionary = {}

static func _cached_texture(path: String, cache: Dictionary, max_side: int) -> Texture2D:
	if cache.has(path):
		return cache[path] as Texture2D
	if _missing.has(path) or not ResourceLoader.exists(path):
		_missing[path] = true
		cache[path] = null
		return null
	var res = load(path)
	if not (res is Texture2D):
		_missing[path] = true
		cache[path] = null
		return null
	var tex := res as Texture2D
	if max_side > 0:
		# Les sprites sources font jusqu'à 250 px : un rééchantillonnage Lanczos vers 96 px
		# évite le crénelage quand le HUD les affiche à 14–40 px.
		var img := tex.get_image()
		if img != null and not img.is_empty():
			if img.is_compressed():
				img.decompress()
			var sz := img.get_size()
			var factor := float(max_side) / float(maxi(sz.x, sz.y))
			if factor < 0.99:
				img.resize(maxi(1, int(round(sz.x * factor))), maxi(1, int(round(sz.y * factor))), Image.INTERPOLATE_LANCZOS)
			tex = ImageTexture.create_from_image(img)
	cache[path] = tex
	return tex

## Texture d'une icône du HUD (null si absente : HudGlyph dessine alors son pictogramme vectoriel).
static func icon_texture(key: String) -> Texture2D:
	if not ICONS.has(key):
		return null
	var spec: Array = ICONS[key]
	return _cached_texture(PRISON_ROOT + str(spec[0]), _icon_cache, 96)

static func icon_uses_tint(key: String) -> bool:
	if not ICONS.has(key):
		return false
	return bool((ICONS[key] as Array)[1])

## Texture d'interface (fond de bouton, etc.).
static func sprite_texture(key: String) -> Texture2D:
	if not SPRITES.has(key):
		return null
	return _cached_texture(PRISON_ROOT + str(SPRITES[key]), _sprite_cache, 0)

static func _model_scene(model_name: String) -> PackedScene:
	if _scene_cache.has(model_name):
		return _scene_cache[model_name] as PackedScene
	if _missing.has(model_name):
		return null
	var path := MODELS_DIR + model_name + ".glb"
	if not ResourceLoader.exists(path):
		_missing[model_name] = true
		_scene_cache[model_name] = null
		return null
	var res = load(path)
	if not (res is PackedScene):
		_missing[model_name] = true
		_scene_cache[model_name] = null
		return null
	_scene_cache[model_name] = res
	return res as PackedScene

static func _aabb_in_parent(root: Node3D) -> AABB:
	# Emprise des maillages dans le repère du parent de root (racine GLB incluse).
	var out := AABB()
	var has_box := false
	var stack: Array = [[root, root.transform]]
	while not stack.is_empty():
		var item: Array = stack.pop_back()
		var node: Node3D = item[0] as Node3D
		var xf: Transform3D = item[1] as Transform3D
		if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
			var box: AABB = xf * (node as MeshInstance3D).get_aabb()
			if has_box:
				out = out.merge(box)
			else:
				out = box
				has_box = true
		for child in node.get_children():
			if child is Node3D:
				stack.append([child, xf * (child as Node3D).transform])
	return out

## Instancie un GLB, l'oriente (lacet), le met à l'échelle pour tenir dans les limites demandées
## (0 = non borné) puis le centre au sol (pieds à y = 0, centre x/z à l'origine du wrapper).
## Renvoie un Node3D "ApkModel" avec la méta "apk_height" (hauteur finale), ou null si absent.
static func fitted_model(model_name: String, max_w: float = 0.0, max_d: float = 0.0, max_h: float = 1.8, yaw_deg: float = 0.0) -> Node3D:
	var scene := _model_scene(model_name)
	if scene == null:
		return null
	var inst := scene.instantiate() as Node3D
	if inst == null:
		return null
	inst.rotation_degrees.y = yaw_deg
	var wrapper := Node3D.new()
	wrapper.name = "ApkModel"
	wrapper.add_child(inst)
	var bb := _aabb_in_parent(inst)
	if bb.size.y < 0.0001 or bb.size.x < 0.0001 or bb.size.z < 0.0001:
		wrapper.free()
		return null
	var sc := max_h / bb.size.y
	if max_w > 0.0:
		sc = minf(sc, max_w / bb.size.x)
	if max_d > 0.0:
		sc = minf(sc, max_d / bb.size.z)
	inst.scale = inst.scale * sc
	bb = _aabb_in_parent(inst)
	var center := bb.get_center()
	inst.position -= Vector3(center.x, bb.position.y, center.z)
	wrapper.set_meta("apk_source", model_name)
	wrapper.set_meta("apk_height", bb.size.y)
	return wrapper

## Variante de fitted_model à emprise imposée : le modèle est étiré indépendamment
## sur X, Y et Z pour occuper exactement target_w × target_d × target_h (mètres),
## centré au sol. yaw_deg = 0/180 garde les axes ; 90/270 échange largeur et profondeur.
## Sert au mobilier et aux véhicules placés dans des emplacements fixes.
static func boxed_model(model_name: String, target_w: float, target_d: float, target_h: float, yaw_deg: float = 0.0) -> Node3D:
	var scene := _model_scene(model_name)
	if scene == null:
		return null
	var inst := scene.instantiate() as Node3D
	if inst == null:
		return null
	var wrapper := Node3D.new()
	wrapper.name = "ApkBoxed"
	wrapper.add_child(inst)
	var bb := _aabb_in_parent(inst)
	if bb.size.y < 0.0001 or bb.size.x < 0.0001 or bb.size.z < 0.0001:
		wrapper.free()
		return null
	var quarter := absf(fposmod(yaw_deg, 180.0) - 90.0) < 1.0
	var sx := (target_d if quarter else target_w) / bb.size.x
	var sz := (target_w if quarter else target_d) / bb.size.z
	var sy := target_h / bb.size.y
	inst.scale = Vector3(inst.scale.x * sx, inst.scale.y * sy, inst.scale.z * sz)
	inst.rotation_degrees.y = yaw_deg
	bb = _aabb_in_parent(inst)
	var center := bb.get_center()
	inst.position -= Vector3(center.x, bb.position.y, center.z)
	wrapper.set_meta("apk_source", model_name)
	wrapper.set_meta("apk_height", target_h)
	return wrapper

static func character_variant(role: String, seed_value: int, female: bool, pedestrian: bool = false) -> String:
	var list_key := role
	if female and CHARACTERS.has(role + "_f"):
		list_key = role + "_f"
	var arr: Array = CHARACTERS.get(list_key, [])
	if arr.is_empty():
		arr = CHARACTERS.get(role, [])
	if arr.is_empty():
		arr = CHARACTERS.get("customer", [])
	if arr.is_empty():
		return ""
	var shift := 5 if pedestrian else 1
	return str(arr[absi(seed_value * 7 + shift) % arr.size()])

## Personnage GLB orienté vers -Z (comme les personnages procéduraux du jeu).
static func character_model(role: String, seed_value: int, female: bool, height: float = 1.8) -> Node3D:
	var pedestrian := role == "pedestrian"
	var variant := character_variant(role, seed_value, female, pedestrian)
	if variant == "":
		return null
	# Les GLB des APK regardent +Z : demi-tour pour regarder vers -Z (avant du jeu).
	return fitted_model(variant, 0.0, 0.0, height, 180.0)
