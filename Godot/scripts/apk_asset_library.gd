class_name ApkAssetLibrary
extends RefCounted
## Accès centralisé aux assets des APK décompilés (Prison Empire Tycoon, TV Empire Tycoon,
## Hotel Empire Tycoon, Idle Police Tycoon, Police Chief, Empire TV Tycoon, Lumber Inc).
## Les ressources importées sont chargées à la demande puis mises en cache. En cas de fichier
## absent ou illisible, les fonctions renvoient null : l'appelant garde son repli procédural.

const PRISON_ROOT := "res://assets/apk/prison_empire/"
const MODELS_DIR := "res://assets/apk/prison_empire/models/"

## Racines par jeu. Un modèle préfixé "hotel:hq_management_desk" pointe vers
## res://assets/apk/hotel_empire_tycoon/models/hq_management_desk.glb.
const ROOTS := {
	"prison": "res://assets/apk/prison_empire/",
	"tv": "res://assets/apk/tv_empire_tycoon/",
	"hotel": "res://assets/apk/hotel_empire_tycoon/",
	"police": "res://assets/apk/idle_police_tycoon/",
	"chief": "res://assets/apk/police_chief/",
	"empire": "res://assets/apk/empire_tv_tycoon/",
	"lumber": "res://assets/apk/lumber_inc/",
}

## Icônes du HUD : clé HudGlyph -> [jeu, chemin relatif, teinté par la couleur demandée].
## Mélange des jeux Tycoon : icônes colorées (pièces, étoile, récompense, énergie, validation)
## et silhouettes blanches teintables (personnes, engrenage, mobilier, pictos de pièce).
const ICONS := {
	"coin": ["hotel", "ui/sprites/icon_coin_pile.png", false],
	"star": ["tv", "ui/sprites/icon_star.png", false],
	"level": ["tv", "ui/sprites/icon_star_up.png", false],
	"people": ["tv", "ui/sprites/icon_main_employees.png", true],
	"bolt": ["police", "ui/sprites/icon_energy_big.png", false],
	"gear": ["tv", "ui/sprites/icon_settings.png", true],
	"gift": ["tv", "ui/sprites/icon_dailyreward.png", false],
	"check": ["hotel", "ui/sprites/icon_build_check.png", false],
	"tab_shop": ["tv", "ui/sprites/icon_item_furnitures.png", true],
	"tab_workbenches": ["tv", "ui/sprites/icon_item_table.png", true],
	"tab_employees": ["tv", "ui/sprites/icon_main_employees.png", true],
	"tab_tools": ["hotel", "ui/sprites/icon_hammer_small.png", true],
	"tab_contracts": ["tv", "ui/sprites/icon_main_missions.png", true],
	"room_default": ["tv", "ui/sprites/icon_zone_waitingroom.png", true],
	"room_workshop": ["hotel", "ui/sprites/icon_hammer_small.png", true],
	"room_reception": ["tv", "ui/sprites/icon_zone_reception.png", true],
	"room_office": ["hotel", "ui/sprites/icon_management_rooms.png", true],
	"room_break": ["tv", "ui/sprites/icon_zone_breakroom.png", true],
	"room_lab": ["police", "ui/sprites/icon_laboratory_desk.png", true],
	"room_premium_lab": ["tv", "ui/sprites/icon_item_server.png", true],
	"room_showroom": ["tv", "ui/sprites/icon_item_tv.png", true],
	"room_storage": ["tv", "ui/sprites/icon_item_locker.png", true],
	"room_delivery": ["police", "ui/sprites/icon_police_van.png", true],
	"room_parking": ["tv", "ui/sprites/icon_zone_parking.png", true],
}

## Autres sprites d'interface : [jeu, chemin relatif] (fond de bouton, affiches TV Empire).
const SPRITES := {
	"button_dark_blue": ["prison", "ui/sprites/button_dark_blue.png"],
	# Sprites UI réels de Prison Empire Tycoon (APK décompilé, ui/sprites/).
	"prison_hand": ["prison", "ui/sprites/icon_hand.png"],
	"prison_money": ["prison", "ui/sprites/icon_money.png"],
	"prison_people": ["prison", "ui/sprites/icon_people.png"],
	"prison_guard": ["prison", "ui/sprites/icon_guard.png"],
	"prison_janitor": ["prison", "ui/sprites/icon_janitor.png"],
	"prison_button_green": ["prison", "ui/sprites/button_green.png"],
	"prison_button_red": ["prison", "ui/sprites/button_red.png"],
	"prison_button_gold": ["prison", "ui/sprites/button_gold.png"],
	"prison_button_grey": ["prison", "ui/sprites/button_grey.png"],
	# Icônes réelles de la barre supérieure Prison Empire Tycoon (billet, graphique, éclair,
	# diamant, lune, info, plus ; le compteur de clients réutilise prison_people).
	"pet_bar_money": ["prison", "ui/sprites/icon_money.png"],
	"pet_bar_balance": ["prison", "ui/sprites/icon_balance.png"],
	"pet_bar_energy": ["prison", "ui/sprites/icon_energy.png"],
	"pet_bar_gems": ["prison", "ui/sprites/icon_gems.png"],
	"pet_bar_sleep": ["prison", "ui/sprites/icon_sleep.png"],
	"pet_bar_info": ["prison", "ui/sprites/icon_information.png"],
	"pet_bar_plus": ["prison", "ui/sprites/icon_plus__s1206.png"],
	"empire_show_news": ["empire", "ui/sprites/news4.png"],
	"empire_show_award": ["empire", "ui/sprites/award1.png"],
	"empire_show_comedy": ["empire", "ui/sprites/comedy2.png"],
}

## Pictogramme de l'en-tête du panneau de pièce (clé ICONS) par identifiant de pièce.
const ROOM_ICONS := {
	"main_workshop": "room_workshop",
	"reception": "room_reception",
	"office": "room_office",
	"break_room": "room_break",
	"laboratory": "room_lab",
	"premium_lab": "room_premium_lab",
	"showroom": "room_showroom",
	"storage": "room_storage",
	"delivery_zone": "room_delivery",
	"parking_part_1": "room_parking",
	"parking_part_2": "room_parking",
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
static var _arm_mesh_cache: Dictionary = {}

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

static func _root_for(game_key: String) -> String:
	if ROOTS.has(game_key):
		return str(ROOTS[game_key])
	return ""

## Texture d'une icône du HUD (null si absente : HudGlyph dessine alors son pictogramme vectoriel).
static func icon_texture(key: String) -> Texture2D:
	if not ICONS.has(key):
		return null
	var spec: Array = ICONS[key]
	var root := _root_for(str(spec[0]))
	if root == "":
		return null
	return _cached_texture(root + str(spec[1]), _icon_cache, 96)

static func icon_uses_tint(key: String) -> bool:
	if not ICONS.has(key):
		return false
	return bool((ICONS[key] as Array)[2])

## Pictogramme (clé ICONS) de l'en-tête du panneau de pièce.
static func room_icon_key(room_id: String) -> String:
	return str(ROOM_ICONS.get(room_id, "room_default"))

## Texture d'interface (fond de bouton, affiches de show TV).
static func sprite_texture(key: String) -> Texture2D:
	if not SPRITES.has(key):
		return null
	var spec: Array = SPRITES[key]
	var root := _root_for(str(spec[0]))
	if root == "":
		return null
	return _cached_texture(root + str(spec[1]), _sprite_cache, 0)

static func _model_path(model_name: String) -> String:
	## "jeu:nom" -> models/nom.glb du jeu ; "nom" seul -> Prison Empire (compatibilité).
	if model_name.contains(":"):
		var parts := model_name.split(":", true, 1)
		var root := _root_for(str(parts[0]))
		if root == "":
			return ""
		return root + "models/" + str(parts[1]) + ".glb"
	return MODELS_DIR + model_name + ".glb"

static func _model_scene(model_name: String) -> PackedScene:
	if _scene_cache.has(model_name):
		return _scene_cache[model_name] as PackedScene
	if _missing.has("model:" + model_name):
		return null
	var path := _model_path(model_name)
	if path == "" or not ResourceLoader.exists(path):
		_missing["model:" + model_name] = true
		_scene_cache[model_name] = null
		return null
	var res = load(path)
	if not (res is PackedScene):
		_missing["model:" + model_name] = true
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

## Dimensions (largeur, hauteur, profondeur) d'un nœud modèle dans le repère de son parent.
static func model_bounds(node: Node3D) -> Vector3:
	return _aabb_in_parent(node).size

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

static func _uf_find(parent: Array, i: int) -> int:
	while int(parent[i]) != i:
		parent[i] = parent[int(parent[i])]
		i = int(parent[i])
	return i

## Duplique le maillage d'un personnage GLB avec, dans UV2, le masque des pièces de bras
## (x = bras côté +X, y = bras côté -X ; 1 = sommet du bras, 0 = corps). Les GLB low-poly
## sont découpés en pièces séparées : une pièce est un bras si elle tient d'un seul côté,
## reste dans la zone des bras et atteint le bord extérieur du bras (0,35 × échelle).
## Le maillage est mis en cache : un seul calcul par modèle GLB.
static func arm_weighted_mesh(mesh: Mesh) -> ArrayMesh:
	var src := mesh as ArrayMesh
	if src == null or src.get_surface_count() == 0:
		return null
	var key := src.get_instance_id()
	if _arm_mesh_cache.has(key):
		return (_arm_mesh_cache[key] as Array)[1] as ArrayMesh
	var hs := src.get_aabb().size.y / 1.70
	if hs < 0.05:
		hs = 1.0
	var out := ArrayMesh.new()
	out.resource_name = src.resource_name
	var any_arm := false
	for s in src.get_surface_count():
		var arrays: Array = src.surface_get_arrays(s)
		if arrays.is_empty() or arrays[Mesh.ARRAY_VERTEX] == null:
			continue
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var count := verts.size()
		if count == 0:
			continue
		var uv2 := PackedVector2Array()
		uv2.resize(count)
		var idx := PackedInt32Array()
		if arrays[Mesh.ARRAY_INDEX] != null:
			idx = arrays[Mesh.ARRAY_INDEX] as PackedInt32Array
		# Composantes connexes : union-find des sommets reliés par les triangles.
		var parent: Array = []
		parent.resize(count)
		for i in count:
			parent[i] = i
		var tri_count := idx.size() / 3 if not idx.is_empty() else count / 3
		for t in tri_count:
			var ia := idx[t * 3] if not idx.is_empty() else t * 3
			var ib := idx[t * 3 + 1] if not idx.is_empty() else t * 3 + 1
			var ic := idx[t * 3 + 2] if not idx.is_empty() else t * 3 + 2
			var ra := _uf_find(parent, ia)
			var rb := _uf_find(parent, ib)
			if ra != rb:
				parent[rb] = ra
			var rc := _uf_find(parent, ic)
			var ra2 := _uf_find(parent, ia)
			if ra2 != rc:
				parent[rc] = ra2
		var groups := {}
		for i in count:
			var root := _uf_find(parent, i)
			if not groups.has(root):
				groups[root] = []
			(groups[root] as Array).append(i)
		for g in groups.values():
			var members: Array = g as Array
			var xmin := 1e9
			var xmax := -1e9
			var ymin := 1e9
			var ymax := -1e9
			for vi in members:
				var p := verts[int(vi)]
				xmin = minf(xmin, p.x)
				xmax = maxf(xmax, p.x)
				ymin = minf(ymin, p.y)
				ymax = maxf(ymax, p.y)
			var side := 0
			if xmin > 0.17 * hs:
				side = 1
			elif xmax < -0.17 * hs:
				side = -1
			if side == 0:
				continue
			var axmax := maxf(absf(xmin), absf(xmax))
			if ymax > 1.33 * hs or ymin < 0.45 * hs or axmax < 0.35 * hs:
				continue
			any_arm = true
			var mask := Vector2(1.0, 0.0) if side > 0 else Vector2(0.0, 1.0)
			for vi in members:
				uv2[int(vi)] = mask
		arrays[Mesh.ARRAY_TEX_UV2] = uv2
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		var mat := src.surface_get_material(s)
		if mat != null:
			out.surface_set_material(out.get_surface_count() - 1, mat)
	var result: ArrayMesh = out if any_arm else null
	# Le maillage source reste référencé : l'identifiant d'instance ne peut pas être réutilisé.
	_arm_mesh_cache[key] = [src, result]
	return result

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
