extends SceneTree
## Test headless de la galerie ApkGallery : 7 jeux (4 types d'onglets chacun), compteurs,
## TextAssets, interfaces, aperçus GLB et sprite TV Empire, sélecteurs de jeu et de type.
## Lancer : godot --headless --path Godot --script res://tests/apk_gallery_test.gd

var _checks := 0
var _fails := 0


func _initialize() -> void:
	call_deferred("_run")


func _check(cond: bool, label: String) -> void:
	_checks += 1
	if not cond:
		_fails += 1
		print("[FAIL] ", label)


func _wait(frames: int = 3) -> void:
	for i in frames:
		await process_frame


func _tree_count(item: TreeItem) -> int:
	var n := 1
	for c in item.get_children():
		n += _tree_count(c)
	return n


func _find_item(item: TreeItem, needle: String) -> TreeItem:
	if item.get_text(0).to_lower() == needle.to_lower():
		return item
	for c in item.get_children():
		var r := _find_item(c, needle)
		if r != null:
			return r
	return null


func _mesh_stats(node: Node) -> Dictionary:
	var tris := 0
	var verts := 0
	var surfaces := 0
	for n in node.find_children("*", "MeshInstance3D", true, false):
		var mi: MeshInstance3D = n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s in mi.mesh.get_surface_count():
			var arrays: Array = mi.mesh.surface_get_arrays(s)
			if arrays.is_empty():
				continue
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			verts += v.size()
			var idx_value = arrays[Mesh.ARRAY_INDEX] if arrays.size() > Mesh.ARRAY_INDEX else null
			var tri_count := 0
			if idx_value is PackedInt32Array:
				tri_count = int((idx_value as PackedInt32Array).size() / 3)
			if tri_count == 0:
				tri_count = int(v.size() / 3)
			tris += tri_count
			surfaces += 1
	return {"triangles": tris, "vertices": verts, "surfaces": surfaces}


func _finish() -> void:
	print("=== %d vérifications, %d échec(s) ===" % [_checks, _fails])
	quit(1 if _fails > 0 else 0)


func _run() -> void:
	var packed: PackedScene = load("res://scenes/ApkGallery.tscn")
	_check(packed != null, "scène ApkGallery chargeable")
	if packed == null:
		_finish()
		return
	var g = packed.instantiate()
	root.add_child(g)
	await _wait(5)
	_check(g._game_buttons.size() == 7 and g._kind_buttons.size() == 4, "7 jeux, 4 types d'onglets")
	_check(g._hierarchies.is_empty(), "hiérarchies chargées à la demande")

	# --- Compteurs des onglets 2D/UI et modèles ---
	g._on_tab_selected("ui_prison")
	await _wait(3)
	_check(g._items.size() == 2222, "Prison 2D/UI = 2222")
	g._on_tab_selected("models_prison")
	await _wait(3)
	_check(g._items.size() == 10118 and g._model_buttons.size() == 24, "Prison modèles = 10118, 24 par page")
	g._on_tab_selected("ui_lumber")
	await _wait(3)
	_check(g._items.size() == 115, "Lumber 2D/UI = 115")
	g._on_tab_selected("models_lumber")
	await _wait(3)
	_check(g._items.size() == 13, "Lumber modèles = 13")

	# --- Nouveaux jeux : Hotel Empire Tycoon, Idle Police Tycoon, Police Chief ---
	g._on_tab_selected("ui_hotel")
	await _wait(3)
	_check(g._items.size() == 913, "Hotel 2D/UI = 913")
	g._on_tab_selected("models_hotel")
	await _wait(3)
	_check(g._items.size() == 7670, "Hotel modèles = 7670")
	g._on_tab_selected("ui_idlepolice")
	await _wait(3)
	_check(g._items.size() == 856, "Idle Police 2D/UI = 856")
	g._on_tab_selected("models_idlepolice")
	await _wait(3)
	_check(g._items.size() == 3406, "Idle Police modèles = 3406")
	g._on_tab_selected("ui_policechief")
	await _wait(3)
	_check(g._items.size() == 4096, "Police Chief 2D/UI = 4096")
	g._on_tab_selected("models_policechief")
	await _wait(3)
	_check(g._items.size() == 1494, "Police Chief modèles = 1494")
	g._on_tab_selected("ui_empiretv")
	await _wait(3)
	_check(g._items.size() == 1587, "Empire TV 2D/UI = 1587")
	g._on_tab_selected("models_empiretv")
	await _wait(3)
	_check(g._items.size() == 13, "Empire TV modèles = 13")
	g._on_tab_selected("ui_tvempire")
	await _wait(3)
	_check(g._items.size() == 672, "TV Empire 2D/UI = 672")
	g._on_tab_selected("models_tvempire")
	await _wait(3)
	_check(g._items.size() == 3540, "TV Empire modèles = 3540")
	# Sélecteurs de jeu et de type
	g._on_game_selected("hotel")
	await _wait(3)
	_check(g._tab == "models_hotel" and g._items.size() == 7670, "sélecteur de jeu garde le type")
	g._on_kind_selected("ui")
	await _wait(3)
	_check(g._tab == "ui_hotel" and g._items.size() == 913, "sélecteur de type garde le jeu")

	# --- Textes Prison ---
	g._on_tab_selected("texts_prison")
	await _wait(3)
	_check(g._items.size() == 532, "Prison textes = 532")
	var all_ok := true
	for item in g._items:
		g._load_text_preview(item)
		if g._text_editor.text.is_empty() and int(item.get("bytes", 0)) > 0:
			all_ok = false
	_check(all_ok, "les 532 textes Prison se chargent")
	g._search_edit.text = "EN_TUTORIAL"
	g._search = "EN_TUTORIAL"
	g._apply_search()
	await _wait(2)
	_check(g._items.size() == 1 and str(g._items[0].get("name", "")) == "EN_TUTORIAL", "recherche texte EN_TUTORIAL")
	g._search_edit.text = ""
	g._search = ""
	g._apply_search()
	await _wait(2)
	g._on_text_button(g._items[0])
	g._on_next_page()
	await _wait(3)
	var start: int = g._page * g.PAGE_TEXTS
	var end: int = mini(start + g.PAGE_TEXTS, g._items.size())
	var text_on_page := false
	for i in range(start, end):
		if str(g._items[i].get("file", "")) == g._selected_text_file:
			text_on_page = true
	_check(text_on_page, "sélection texte conservée sur la page 2")

	# --- Textes Lumber ---
	g._on_tab_selected("texts_lumber")
	await _wait(3)
	_check(g._items.size() == 7, "Lumber textes = 7")
	var lumber_texts_ok := true
	for item in g._items:
		g._load_text_preview(item)
		if g._text_editor.text.is_empty() and int(item.get("bytes", 0)) > 0:
			lumber_texts_ok = false
	_check(lumber_texts_ok, "les 7 textes Lumber se chargent")

	# --- Textes des nouveaux jeux ---
	for case in [["texts_hotel", 523, "Hotel"], ["texts_idlepolice", 395, "Idle Police"], ["texts_policechief", 2309, "Police Chief"], ["texts_empiretv", 13, "Empire TV"], ["texts_tvempire", 342, "TV Empire"]]:
		g._on_tab_selected(case[0])
		await _wait(3)
		_check(g._items.size() == case[1], "%s textes = %d" % [case[2], case[1]])
		var game_texts_ok := true
		for item in g._items:
			g._load_text_preview(item)
			if g._text_editor.text.is_empty() and int(item.get("bytes", 0)) > 0:
				game_texts_ok = false
		_check(game_texts_ok, "les %d textes %s se chargent" % [case[1], case[2]])

	# --- Interface Prison ---
	g._on_tab_selected("hierarchy_prison")
	await _wait(4)
	_check(g._hierarchy_view.size() == 8 and g._hierarchy_matches == 276, "Prison interface = 8 Canvas, 276 nœuds")
	_check(g._hierarchy_lines == 276, "Prison interface = 276 lignes")
	var root_item: TreeItem = g._hierarchy_tree.get_root()
	_check(root_item.get_child_count() == 8, "arbre Prison = 8 racines Canvas")
	var total := 0
	for c in root_item.get_children():
		total += _tree_count(c)
	_check(total == 276, "arbre Prison = 276 items")
	var canvas0 := root_item.get_child(0)
	_check(canvas0.get_text(0) == "UI Container", "premier Canvas = UI Container")
	canvas0.select(0)
	g._on_hierarchy_item_selected()
	await _wait(2)
	_check(g._hierarchy_canvas_label.visible and g._hierarchy_canvas_label.text.contains("path_id"), "Canvas : path_id affiché")
	_check(g._hierarchy_json.text.contains("\"canvas\""), "JSON du Canvas : bloc canvas")
	var leaf := _find_item(root_item, "YesButton")
	_check(leaf != null, "nœud YesButton présent dans l'arbre")
	if leaf != null:
		leaf.select(0)
		g._on_hierarchy_item_selected()
		await _wait(2)
		_check(g._hierarchy_title.text == "YesButton", "détail YesButton")
		_check(g._hierarchy_path_label.text.contains("NewVersionPopup"), "chemin YesButton")
		_check(g._hierarchy_rect.text.contains("RectTransform"), "RectTransform YesButton")
		_check(g._hierarchy_json.text.contains("rect_transform") and g._hierarchy_json.text.contains("YesLabel"), "JSON YesButton")
		_check(not g._hierarchy_canvas_label.visible, "pas de ligne Canvas sur un enfant")
		var leaf_path := "UI Container / NewVersionPopup / Content / YesButton"
		_check(g._selected_hierarchy_path == leaf_path, "chemin mémorisé")
		g._search_edit.text = "Popup"
		g._search = "Popup"
		g._apply_search()
		await _wait(3)
		_check(g._hierarchy_matches == 20 and g._hierarchy_view.size() == 6, "filtre Popup = 20 trouvés sur 6 Canvas")
		var froot: TreeItem = g._hierarchy_tree.get_root()
		var fcount := 0
		for c in froot.get_children():
			fcount += _tree_count(c)
		_check(fcount == 103 and g._hierarchy_lines == 103, "filtre Popup = 103 lignes affichées")
		_check(g._count_label.text.contains("trouvé") and g._count_label.text.contains("ligne"), "compteur filtre : trouvés + lignes")
		g._search_edit.text = "zzzz"
		g._search = "zzzz"
		g._apply_search()
		await _wait(2)
		_check(g._hierarchy_view.is_empty() and g._content_child is Label, "filtre sans résultat = Label")
		g._search_edit.text = ""
		g._search = ""
		g._apply_search()
		await _wait(3)
		_check(g._selected_hierarchy_path == leaf_path, "sélection restaurée après filtre")
		_check(g._hierarchy_title.text == "YesButton", "détail YesButton restauré")

	# --- Interface Lumber ---
	g._on_tab_selected("hierarchy_lumber")
	await _wait(4)
	_check(g._hierarchy_view.size() == 4 and g._hierarchy_matches == 27, "Lumber interface = 4 Canvas, 27 nœuds")
	var lroot: TreeItem = g._hierarchy_tree.get_root()
	_check(lroot.get_child_count() == 4, "arbre Lumber = 4 racines Canvas")
	var note_found := false
	for node in g._content_child.find_children("*", "Label", true, false):
		var label := node as Label
		if label and label.text.contains("Addressables"):
			note_found = true
	_check(note_found, "note Addressables visible pour Lumber")

	# --- Interfaces des nouveaux jeux ---
	g._on_tab_selected("hierarchy_hotel")
	await _wait(4)
	_check(g._hierarchy_view.size() == 73 and g._hierarchy_matches == 10132, "Hotel interface = 73 Canvas, 10 132 nœuds")
	g._on_tab_selected("hierarchy_idlepolice")
	await _wait(4)
	_check(g._hierarchy_view.size() == 56 and g._hierarchy_matches == 4951, "Idle Police interface = 56 Canvas, 4 951 nœuds")
	g._on_tab_selected("hierarchy_policechief")
	await _wait(4)
	_check(g._hierarchy_view.size() == 1072 and g._hierarchy_matches == 43642, "Police Chief interface = 1 072 Canvas, 43 642 nœuds")
	g._on_tab_selected("hierarchy_tvempire")
	await _wait(4)
	_check(g._hierarchy_view.size() == 54 and g._hierarchy_matches == 6278, "TV Empire interface = 54 Canvas, 6 278 nœuds")
	g._on_tab_selected("hierarchy_empiretv")
	await _wait(4)
	_check(g._hierarchy_view.is_empty() and g._content_child is Label, "Empire TV interface = aucune arborescence (0 Canvas)")

	# --- Aperçu tronqué des TextAssets géants (Hotel gameData : 1,43 Mo sur une ligne) ---
	g._on_tab_selected("texts_hotel")
	await _wait(3)
	var big_item: Dictionary = {}
	for item in g._items:
		if str(item.get("name", "")).begins_with("hotel-gameData"):
			big_item = item
			break
	_check(not big_item.is_empty(), "TextAsset géant hotel-gameData présent")
	if not big_item.is_empty():
		g._load_text_preview(big_item)
		_check(g._text_info.text.contains("aperçu tronqué") and g._text_editor.text.length() <= g.TEXT_PREVIEW_MAX_CHARS + 400, "aperçu tronqué pour hotel-gameData")

	# --- Overlay et Échap ---
	g._on_tab_selected("ui_prison")
	await _wait(3)
	g._show_overlay(g._items[0])
	await _wait(2)
	_check(g._overlay.visible, "overlay image ouvert")
	var ev := InputEventKey.new()
	ev.keycode = KEY_ESCAPE
	ev.physical_keycode = KEY_ESCAPE
	ev.pressed = true
	Input.parse_input_event(ev)
	await _wait(3)
	_check(not g._overlay.visible, "Échap ferme l'overlay")

	# --- Aperçu GLB TV Empire ---
	g._on_tab_selected("models_tvempire")
	await _wait(3)
	var tv_first: Dictionary = g._items[0]
	_check(g._selected_model_file == str(tv_first.get("file", "")) and not g._model_info.text.contains("Impossible"), "TV Empire : modèle chargé automatiquement à l'ouverture de l'onglet")
	var auto_stats: Dictionary = _mesh_stats(g._holder)
	_check(g._holder.get_child_count() == 1 and int(auto_stats.get("surfaces", 0)) > 0 and int(auto_stats.get("triangles", 0)) > 0, "aperçu GLB TV Empire : maillage chargé sans clic")
	var arrow: Dictionary = {}
	for item in g._items:
		if str(item.get("name", "")) == "Arrow":
			arrow = item
			break
	_check(not arrow.is_empty() and g._model_buttons.has(str(arrow.get("file", ""))), "TV Empire : bouton du modèle Arrow présent")
	if not arrow.is_empty() and g._model_buttons.has(str(arrow.get("file", ""))):
		var arrow_button: Button = g._model_buttons[str(arrow.get("file", ""))]
		arrow_button.pressed.emit()
		await _wait(2)
		_check(g._selected_model_file == "models/Arrow.glb" and g._model_info.text.contains("Arrow") and g._model_info.text.contains("6 triangles") and g._model_info.text.contains("tv_resources_atlas_interior"), "aperçu GLB TV Empire : le bouton Arrow change le modèle")
		var arrow_stats: Dictionary = _mesh_stats(g._holder)
		var arrow_scene: Node = g._holder.get_child(0) if g._holder.get_child_count() == 1 else null
		var framing_ok := false
		if arrow_scene != null:
			# Le présentoir tourne dans _process : on remet sa rotation à zéro pour
			# retrouver l'AABB calculée par _load_model au chargement.
			g._holder.rotation = Vector3.ZERO
			var box: AABB = g._combined_aabb(arrow_scene)
			var radius := maxf(box.size.length() * 0.5, 0.05)
			framing_ok = absf(g._cam.size - radius * 2.15) < 0.01 and absf(g._cam.position.length() - radius * 4.0) < 0.01
		_check(g._holder.get_child_count() == 1 and int(arrow_stats.get("surfaces", 0)) > 0 and int(arrow_stats.get("triangles", 0)) == int(arrow.get("triangles", 0)) and int(arrow_stats.get("vertices", 0)) > 0 and framing_ok, "aperçu GLB TV Empire : géométrie réelle, matériau et cadrage")

	# --- Aperçu sprite TV Empire ---
	g._on_tab_selected("ui_tvempire")
	await _wait(3)
	var tv_sprite_index := -1
	for i in g._items.size():
		var item: Dictionary = g._items[i]
		if item.get("kind") == "sprite" and str(item.get("name", "")) == "quest_toy":
			tv_sprite_index = i
			break
	_check(tv_sprite_index >= 0, "TV Empire : sprite quest_toy présent")
	var tv_card: Control = null
	if tv_sprite_index >= 0:
		var page_start: int = g._page * g.PAGE_UI
		if tv_sprite_index >= page_start and tv_sprite_index < page_start + g.PAGE_UI and g._content_child.get_child_count() > 0:
			var tv_grid: GridContainer = g._content_child.get_child(0) as GridContainer
			if tv_grid != null and tv_sprite_index - page_start < tv_grid.get_child_count():
				tv_card = tv_grid.get_child(tv_sprite_index - page_start) as Control
	_check(tv_card != null, "TV Empire : carte du sprite quest_toy présente dans la grille")
	if tv_card != null:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = true
		tv_card.gui_input.emit(click)
		await _wait(2)
		var tex: Texture2D = g._overlay_image.texture
		_check(g._overlay.visible and g._overlay_title.text == "quest_toy" and tex != null and tex.get_size() == Vector2(340, 403), "aperçu sprite TV Empire : clic sur la carte ouvre l'image 340×403")
		_check(g._overlay_info.text.contains("Sprite UI") and g._overlay_info.text.contains("340×403") and g._overlay_info.text.contains("TV Empire Tycoon"), "aperçu sprite TV Empire : fiche du sprite")
		g._on_overlay_input(click)
		await _wait(2)
		_check(not g._overlay.visible, "clic ferme l'overlay du sprite TV Empire")

	_finish()
