extends SceneTree
## Test headless de la galerie ApkGallery : 8 onglets, compteurs, TextAssets, interfaces.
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
	_check(g._tab_buttons.size() == 8, "8 onglets")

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

	_finish()
