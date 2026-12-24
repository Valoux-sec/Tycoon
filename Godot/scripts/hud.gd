class_name GameHUD
extends "res://scripts/hud_menu.gd"
## Interface du jeu en format vertical (base 720 × 1280) : barre supérieure unique,
## aide, notifications, tutoriel et rafraîchissements.
## Les styles et l'état partagé sont dans hud_style.gd, les popups dans hud_popups.gd,
## le panneau de pièce dans hud_rooms.gd et le menu (lignes et cartes) dans hud_menu.gd.

func setup(p_game: TycoonGame, p_world: ShopWorld) -> void:
	game = p_game
	world = p_world
	layer = 5
	root = Control.new()
	root.name = "HudRoot"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_top_bar()
	_build_help_popup()
	_build_room_panel()
	_build_menu()
	_build_modals()
	_build_level_tip()
	_build_tutorial_overlay()
	# Toasts construits en dernier : ils restent visibles au-dessus des menus, panneaux et modales.
	# Leurs panneaux ignorent la souris pour laisser passer les clics.
	_build_toasts()
	game.toast_requested.connect(_on_toast)
	game.save_recovery_required.connect(_on_save_recovery_required)
	game.state_changed.connect(_on_state_changed)
	game.room_updated.connect(_on_room_updated)
	game.game_reset.connect(_on_game_reset)
	game.offline_report.connect(_on_offline_report)
	_refresh_all()
	_start_boutique_tutorial()

func _bar_panel_sb(pad_y: float = 4.0) -> StyleBoxFlat:
	## Panneau bleu nuit arrondi de la barre supérieure (ombre douce, marges internes).
	var sb := _sb(C_BAR_PANEL, Color(0, 0, 0, 0), 0, 10, 0.0, true)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.28)
	sb.shadow_size = 4
	sb.shadow_offset = Vector2(0, 2)
	sb.content_margin_left = 8.0
	sb.content_margin_right = 8.0
	sb.content_margin_top = pad_y
	sb.content_margin_bottom = pad_y
	return sb

func _pet_bar_sprite(key: String, height: float, fallback: String, fallback_color: Color) -> Control:
	## Sprite réel de la barre PET (billet, graphique, éclair, personnes, diamant, lune, info, plus),
	## avec repli texte si l'asset manque.
	var tex: Texture2D = APK.sprite_texture(key)
	if tex != null:
		var tr := TextureRect.new()
		tr.name = "Icon_" + key
		tr.texture = tex
		var aspect := float(tex.get_width()) / maxf(1.0, float(tex.get_height()))
		tr.custom_minimum_size = Vector2(height * aspect, height)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return tr
	var lbl := _mk_label(fallback, int(height * 0.85), fallback_color)
	lbl.custom_minimum_size = Vector2(height, height)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return lbl

func _bar_label(text: String, size: int, color: Color) -> Label:
	## Chiffre de la barre supérieure : épais, contour sombre, comme les compteurs PET.
	var l := _mk_label(text, size, color)
	l.add_theme_constant_override("outline_size", 4)
	l.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.07, 0.85))
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l

func _build_bar_square_button(node_name: String, bg: Color, sprite_key: String, sprite_height: float, sprite_tint: Color, tip: String, action: Callable) -> Button:
	## Petit bouton carré coloré « + » ou « i » de la barre PET, avec sprite réel centré.
	var btn := Button.new()
	btn.name = node_name
	btn.tooltip_text = tip
	btn.custom_minimum_size = Vector2(28, 28)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.pressed.connect(action)
	var edge := bg.lightened(0.35)
	btn.add_theme_stylebox_override("normal", _btn_sb(bg, edge, false, 0.0, 0.0, 6))
	btn.add_theme_stylebox_override("hover", _btn_sb(bg.lightened(0.12), edge, false, 0.0, 0.0, 6))
	btn.add_theme_stylebox_override("pressed", _btn_sb(bg.darkened(0.14), edge, false, 0.0, 0.0, 6))
	btn.add_theme_stylebox_override("focus", _btn_sb(bg, C_WHITE_WARM, true, 0.0, 0.0, 6))
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.add_child(center)
	var fallback_txt := "i" if sprite_key == "pet_bar_info" else "+"
	var icon := _pet_bar_sprite(sprite_key, sprite_height, fallback_txt, sprite_tint)
	if icon is TextureRect:
		(icon as TextureRect).modulate = sprite_tint
	center.add_child(icon)
	return btn

func _build_top_bar() -> void:
	## Barre supérieure unique et seul HUD permanent (référence PET) : panneau billet +
	## argent et graphique + revenu du jour ; panneau éclair (réputation) et clients
	## (nombre de clients) avec « + » ; panneau diamant (niveau) avec « + » ; barre orange
	## lune + horloge + « i ». Le menu, l'aide, la vitesse et le cadeau
	## s'ouvrent depuis cette barre, rien d'autre ne reste affiché en permanence.
	top_bar = PanelContainer.new()
	top_bar.name = "TopBar"
	top_bar.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_bar)
	_place(top_bar, Control.PRESET_TOP_WIDE, 8, 8, -8, 94)
	var bar := HBoxContainer.new()
	bar.name = "PetTopBar"
	bar.add_theme_constant_override("separation", 8)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(bar)

	# ── Panneau gauche : billet + argent, graphique + revenu du jour ──
	money_panel = PanelContainer.new()
	money_panel.name = "MoneyPanel"
	money_panel.add_theme_stylebox_override("panel", _bar_panel_sb(5.0))
	money_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	money_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	money_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	money_panel.size_flags_stretch_ratio = 1.05
	money_panel.gui_input.connect(_on_money_panel_input)
	bar.add_child(money_panel)
	var mv := VBoxContainer.new()
	mv.name = "MoneyRows"
	mv.add_theme_constant_override("separation", 2)
	mv.alignment = BoxContainer.ALIGNMENT_CENTER
	mv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	money_panel.add_child(mv)
	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 6)
	mrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mv.add_child(mrow)
	mrow.add_child(_pet_bar_sprite("pet_bar_money", BAR_SPRITE_HEIGHT, "€", C_BAR_INCOME))
	money_label = _bar_label("0", 25, C_WHITE)
	money_label.name = "MoneyLabel"
	mrow.add_child(money_label)
	var irow := HBoxContainer.new()
	irow.add_theme_constant_override("separation", 6)
	irow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mv.add_child(irow)
	irow.add_child(_pet_bar_sprite("pet_bar_balance", 22.0, "↗", C_BAR_INCOME))
	income_label = _bar_label("+0", 19, C_BAR_INCOME)
	income_label.name = "IncomeLabel"
	irow.add_child(income_label)

	# ── Panneau central : éclair (réputation) et clients (personnes) + « + » ──
	gauge_panel = PanelContainer.new()
	gauge_panel.name = "GaugePanel"
	gauge_panel.add_theme_stylebox_override("panel", _bar_panel_sb(4.0))
	gauge_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	gauge_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gauge_panel.size_flags_stretch_ratio = 1.18
	bar.add_child(gauge_panel)
	var gv := VBoxContainer.new()
	gv.name = "GaugeRows"
	gv.add_theme_constant_override("separation", 3)
	gv.alignment = BoxContainer.ALIGNMENT_CENTER
	gv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gauge_panel.add_child(gv)
	var grow1 := HBoxContainer.new()
	grow1.add_theme_constant_override("separation", 6)
	grow1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gv.add_child(grow1)
	grow1.add_child(_pet_bar_sprite("pet_bar_energy", 23.0, "⚡", C_PLUS_ORANGE))
	rep_label = _bar_label("0", 21, C_WHITE)
	rep_label.name = "RepLabel"
	rep_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grow1.add_child(rep_label)
	plus_rep_btn = _build_bar_square_button("PlusRepButton", C_PLUS_ORANGE, "pet_bar_plus", 15.0, C_WHITE, "Améliorer la réputation — ouvrir CONTRATS", _open_menu_tab.bind("contracts"))
	grow1.add_child(plus_rep_btn)
	var grow2 := HBoxContainer.new()
	grow2.add_theme_constant_override("separation", 6)
	grow2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gv.add_child(grow2)
	var clients_icon := _pet_bar_sprite("prison_people", 21.0, "👥", C_PLUS_BLUE)
	if clients_icon is TextureRect:
		(clients_icon as TextureRect).modulate = Color(0.70, 0.86, 1.0)
	grow2.add_child(clients_icon)
	clients_label = _bar_label("0", 21, C_WHITE)
	clients_label.name = "ClientsLabel"
	clients_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grow2.add_child(clients_label)
	plus_clients_btn = _build_bar_square_button("PlusClientsButton", C_PLUS_BLUE, "pet_bar_plus", 15.0, C_WHITE, "Plus de clients — ouvrir BOUTIQUE", _open_menu_tab.bind("shop"))
	grow2.add_child(plus_clients_btn)

	# ── Colonne droite : diamant (niveau) + « + » or, barre orange lune + horloge + « i » ──
	var right_col := VBoxContainer.new()
	right_col.name = "PetTopRight"
	right_col.add_theme_constant_override("separation", 6)
	right_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_stretch_ratio = 1.0
	bar.add_child(right_col)
	level_panel = PanelContainer.new()
	level_panel.name = "LevelPanel"
	level_panel.add_theme_stylebox_override("panel", _bar_panel_sb(3.0))
	level_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	level_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	level_panel.custom_minimum_size.x = 186.0
	level_panel.mouse_entered.connect(_on_level_chip_entered)
	level_panel.mouse_exited.connect(_hide_level_tip)
	level_panel.gui_input.connect(_on_level_chip_input)
	level_chip = level_panel
	right_col.add_child(level_panel)
	var lrow := HBoxContainer.new()
	lrow.add_theme_constant_override("separation", 6)
	lrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	level_panel.add_child(lrow)
	lrow.add_child(_pet_bar_sprite("pet_bar_gems", 21.0, "◆", C_PLUS_GOLD))
	level_label = _bar_label("1", 21, C_WHITE)
	level_label.name = "LevelLabel"
	level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lrow.add_child(level_label)
	plus_level_btn = _build_bar_square_button("PlusLevelButton", C_PLUS_GOLD, "pet_bar_plus", 13.0, Color(0.42, 0.16, 0.03), "Progresser — ouvrir CONTRATS", _open_menu_tab.bind("contracts"))
	lrow.add_child(plus_level_btn)
	clock_panel = PanelContainer.new()
	clock_panel.name = "ClockPanel"
	var clock_sb := _sb(C_BAR_ORANGE, Color(0, 0, 0, 0), 0, 10, 0.0, true)
	clock_sb.shadow_color = Color(0.0, 0.0, 0.0, 0.28)
	clock_sb.shadow_size = 4
	clock_sb.shadow_offset = Vector2(0, 2)
	clock_sb.content_margin_left = 8.0
	clock_sb.content_margin_right = 8.0
	clock_sb.content_margin_top = 3.0
	clock_sb.content_margin_bottom = 3.0
	clock_panel.add_theme_stylebox_override("panel", clock_sb)
	clock_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	clock_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	right_col.add_child(clock_panel)
	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 6)
	crow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock_panel.add_child(crow)
	crow.add_child(_pet_bar_sprite("pet_bar_sleep", 22.0, "☾", C_WHITE))
	clock_label = _bar_label("00:00", 20, C_WHITE)
	clock_label.name = "ClockLabel"
	clock_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	crow.add_child(clock_label)
	info_button = _build_bar_square_button("InfoButton", C_INFO_BLUE, "pet_bar_info", 15.0, C_WHITE, "Aide, vitesse et cadeau du jour", _toggle_help_popup)
	crow.add_child(info_button)

func _on_money_panel_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			money_panel.accept_event()
			_on_money_panel_pressed()

func _on_money_panel_pressed() -> void:
	_open_menu_tab("shop")

func _build_level_tip() -> void:
	level_tip = PanelContainer.new()
	level_tip.name = "LevelTip"
	level_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	level_tip.add_theme_stylebox_override("panel", _sb(C_PANEL, C_CYAN, 1, 12, 10.0, true))
	root.add_child(level_tip)
	level_tip_label = _mk_label("", 13, C_TEXT, true)
	level_tip_label.custom_minimum_size.x = LEVEL_TIP_TEXT_WIDTH
	level_tip_label.add_theme_constant_override("line_spacing", 2)
	level_tip.add_child(level_tip_label)
	level_tip.visible = false

func _place_level_tip() -> void:
	if level_tip == null or level_chip == null or top_bar == null:
		return
	var bar_rect := top_bar.get_global_rect()
	var view_w := root.size.x if root != null and root.size.x > 1.0 else 720.0
	# Largeur utile du panneau (marge interne, bordure) + marge droite de l'en-tête.
	var max_x := maxf(8.0, view_w - LEVEL_TIP_TEXT_WIDTH - 34.0)
	var tip_x := clampf(level_chip.get_global_rect().position.x, 8.0, max_x)
	level_tip.position = Vector2(tip_x, bar_rect.end.y + 6.0)

func _show_level_tip(zone: String) -> void:
	if level_tip == null or level_tip_label == null:
		return
	var text := level_label.tooltip_text if level_label != null else ""
	if text == "":
		_hide_level_tip()
		return
	var text_changed := level_tip_label.text != text
	if level_tip.visible and _level_tip_zone == zone and not text_changed:
		return
	_level_tip_zone = zone
	if text_changed:
		level_tip_label.text = text
	_place_level_tip()
	level_tip.visible = true

func _hide_level_tip() -> void:
	_level_tip_zone = ""
	if level_tip != null:
		level_tip.visible = false

func _on_level_chip_entered() -> void:
	_show_level_tip("level")

func _on_level_chip_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		_show_level_tip("level")

# ───────────────────────────── Aide / infos (bouton « i ») ─────────────────────────────

func _build_help_popup() -> void:
	## Panneau ouvert par le bouton « i » de la barre du haut : commandes, vitesse
	## ×1/×2/×4, cadeau du jour et recentrage caméra. Rien de tout cela
	## n'est affiché en permanence.
	help_popup = PanelContainer.new()
	help_popup.name = "HelpPopup"
	help_popup.add_theme_stylebox_override("panel", _sb(C_BAR_PANEL, Color(0.22, 0.32, 0.48, 0.95), 2, 14, 10.0, true))
	help_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	help_popup.visible = false
	root.add_child(help_popup)
	_place(help_popup, Control.PRESET_TOP_WIDE, 10, 100, -10, 100)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	help_popup.add_child(vb)
	vb.add_child(_mk_label("AIDE", 15, C_PET_GOLD))
	var help_lbl := _mk_label("CLIC GAUCHE   Inspecter une pièce\nCLIC DROIT / ZQSD / FLÈCHES   Déplacer la caméra\nMOLETTE   Zoomer\nÉCHAP   Fermer", 12, C_MUTED, true)
	help_lbl.add_theme_constant_override("line_spacing", 3)
	vb.add_child(help_lbl)
	vb.add_child(_hsep())
	# Vitesse du jeu
	var speed_row := HBoxContainer.new()
	speed_row.name = "SpeedRow"
	speed_row.add_theme_constant_override("separation", 6)
	vb.add_child(speed_row)
	var speed_cap := _mk_label("VITESSE", 12, C_PET_BLUE_SOFT)
	speed_cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	speed_cap.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	speed_row.add_child(speed_cap)
	for m in [1, 2, 4]:
		var b := Button.new()
		b.text = "×%d" % m
		b.custom_minimum_size = Vector2(56, 32)
		b.tooltip_text = "Vitesse du jeu ×%d" % m
		b.pressed.connect(_set_speed.bind(float(m)))
		_style_button(b, C_NAVY_BTN, C_MUTED, C_BTN_BORDER, 13, 10, 6)
		speed_row.add_child(b)
		speed_buttons[m] = b
	# Cadeau du jour
	daily_button = Button.new()
	daily_button.name = "DailyButton"
	daily_button.text = "CADEAU"
	daily_button.custom_minimum_size = Vector2(0, 34)
	daily_button.pressed.connect(_on_daily_pressed)
	vb.add_child(daily_button)
	daily_badge = PanelContainer.new()
	daily_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	daily_badge.add_theme_stylebox_override("panel", _sb(C_DANGER, C_WHITE_WARM, 2, 9, 0.0, true))
	daily_badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	daily_badge.offset_left = -26.0
	daily_badge.offset_top = 2.0
	daily_badge.offset_right = -6.0
	daily_badge.offset_bottom = 22.0
	daily_button.add_child(daily_badge)
	var badge_lbl := _mk_label("!", 12, C_WHITE)
	badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	daily_badge.add_child(badge_lbl)
	# Recentrer la caméra
	home_btn = Button.new()
	home_btn.name = "HomeButton"
	home_btn.text = "VUE ATELIER"
	home_btn.tooltip_text = "Recentrer la caméra sur l'atelier"
	home_btn.custom_minimum_size = Vector2(0, 32)
	home_btn.pressed.connect(_on_home_pressed)
	_style_button(home_btn, C_NAVY_BTN, C_TEXT, C_BTN_BORDER, 13, 10, 6)
	vb.add_child(home_btn)

func _open_help_popup() -> void:
	## Overlay temporaire : l'aide referme le menu ou la pièce inspectée et masque
	## l'infobulle niveau et la main du tutoriel.
	if help_popup == null or is_modal_open():
		return
	if menu_open or (menu_panel != null and menu_panel.visible):
		_set_menu_open(false)
	if current_room_id != "" or (room_panel != null and room_panel.visible):
		_close_room_panel()
	_hide_level_tip()
	hide_tutorial_pointer()
	help_popup.visible = true
	_refresh_top_bar()

func _toggle_help_popup() -> void:
	if help_popup == null:
		return
	if help_popup.visible:
		help_popup.visible = false
		return
	_open_help_popup()

func _open_menu_tab(tab: String) -> void:
	## Ouvre le menu AMÉLIORATIONS sur un onglet (panneau argent, « + » réputation/clients/niveau).
	if game == null or menu_panel == null:
		return
	hide_tutorial_pointer()
	if help_popup != null:
		help_popup.visible = false
	var wanted := tab if ["shop", "workbenches", "employees", "tools", "contracts", "system"].has(tab) else "shop"
	active_tab = wanted
	if menu_open and menu_panel.visible:
		_clear_armed()
		_refresh_tab_styles()
		_rebuild_menu_rows(false)
		if tab_buttons.has(active_tab):
			(tab_buttons[active_tab] as Button).grab_focus()
	else:
		_set_menu_open(true)

# ───────────────────────────── Toasts ─────────────────────────────

func _build_toasts() -> void:
	toast_box = VBoxContainer.new()
	toast_box.name = "Toasts"
	toast_box.add_theme_constant_override("separation", 6)
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.alignment = BoxContainer.ALIGNMENT_END
	toast_box.z_index = 100
	root.add_child(toast_box)
	toast_box.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	toast_box.offset_left = 12.0
	toast_box.offset_right = 352.0
	toast_box.offset_top = -420.0
	toast_box.offset_bottom = -146.0

func _toast_color(kind: String) -> Color:
	match kind:
		"success":
			return C_MINT
		"reward":
			return C_GOLD
		"warning":
			return C_WARN
		_:
			return C_CYAN

func _on_toast(text: String, kind: String = "info") -> void:
	if toast_box == null or text == "":
		return
	var col := _toast_color(kind)
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", _sb(C_BG, col, 2, 12, 9.0, true))
	panel.custom_minimum_size = Vector2(330, 0)
	var lbl := _mk_label(text, 12, C_TEXT, true)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.custom_minimum_size.x = 306.0
	panel.add_child(lbl)
	toast_box.add_child(panel)
	while toast_box.get_child_count() > 4:
		var oldest := toast_box.get_child(0)
		toast_box.remove_child(oldest)
		oldest.queue_free()
	var tw := create_tween()
	tw.tween_interval(3.2)
	tw.tween_property(panel, "modulate:a", 0.0, 0.3)
	tw.tween_callback(panel.queue_free)

func _close_menu() -> void:
	_set_menu_open(false)

func _set_menu_open(open: bool) -> void:
	if menu_panel == null:
		return
	menu_open = open
	if open:
		_hide_level_tip()
		hide_tutorial_pointer()
		if help_popup != null:
			help_popup.visible = false
		_close_daily_popup()
	menu_panel.visible = open
	menu_panel.offset_top = MENU_TOP_OFFSET
	if not open:
		_menu_dirty = false
	if open:
		_close_room_panel()
	_clear_armed()
	if world != null:
		world.input_locked = blocks_world_input()
	if open:
		_refresh_tab_styles()
		_rebuild_menu_rows(false)
		if tab_buttons.has(active_tab):
			var active_btn: Button = tab_buttons[active_tab]
			active_btn.grab_focus()

func _on_home_pressed() -> void:
	if help_popup != null:
		help_popup.visible = false
	_close_room_panel()
	if menu_open:
		_set_menu_open(false)
	if world != null:
		world.reset_camera()

func open_room(room_id: String) -> void:
	if game == null or game.room_def(room_id).is_empty():
		return
	_hide_level_tip()
	hide_tutorial_pointer()
	if help_popup != null:
		help_popup.visible = false
	if menu_open:
		_set_menu_open(false)
	current_room_id = room_id
	_room_armed = ""
	_room_selected_item = ""
	_refresh_room_panel()
	if room_panel != null:
		room_panel.visible = true
	if world != null:
		if world._is_portrait_layout():
			var panel_h := 520.0
			if room_panel != null:
				panel_h = maxf(0.0, -room_panel.offset_top)
			world.set_panel_inset(0.0, panel_h)
		else:
			world.set_panel_inset(190.0, 0.0)
		world.focus_room(room_id)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_ESCAPE:
			if quit_save_popup != null and quit_save_popup.visible:
				quit_cancel_requested.emit()
				get_viewport().set_input_as_handled()
			elif save_warning_popup != null and save_warning_popup.visible:
				if _save_warning_can_close():
					_close_save_warning_popup()
				get_viewport().set_input_as_handled()
			elif offline_popup != null and offline_popup.visible:
				_on_offline_dismiss_pressed()
				get_viewport().set_input_as_handled()
			elif daily_popup != null and daily_popup.visible:
				_close_daily_popup()
				get_viewport().set_input_as_handled()
			elif help_popup != null and help_popup.visible:
				help_popup.visible = false
				get_viewport().set_input_as_handled()
			elif menu_open:
				if confirm_key != "":
					_cancel_armed()
				else:
					_set_menu_open(false)
				get_viewport().set_input_as_handled()
			elif room_panel != null and room_panel.visible:
				_close_room_panel()
				get_viewport().set_input_as_handled()

# ───────────────────────────── Rafraîchissements ─────────────────────────────

func _process(delta: float) -> void:
	if game == null:
		return
	if _tutorial_active:
		_place_tutorial()
		_tutorial_elapsed += delta
		if _tutorial_elapsed >= TUTORIAL_AUTO_HIDE:
			hide_tutorial_pointer()
	_bar_accum += delta
	if _bar_accum >= 0.2:
		_bar_accum = 0.0
		_refresh_clock()
		_refresh_clients()
		_refresh_daily_button()
	_menu_refresh_cooldown = maxf(0.0, _menu_refresh_cooldown - delta)
	if menu_open and _menu_dirty and _menu_refresh_cooldown <= 0.0:
		# Ne pas reconstruire les lignes pendant un clic maintenu : le bouton serait détruit
		# entre l'appui et le relâchement, et le clic serait perdu.
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			return
		_menu_refresh_cooldown = MENU_REFRESH_INTERVAL
		_rebuild_menu_rows(true)

func _on_state_changed() -> void:
	_ui_dirty = true
	if not _ui_flush_queued:
		_ui_flush_queued = true
		call_deferred("_flush_ui")

func _flush_ui() -> void:
	_ui_flush_queued = false
	if _ui_dirty and game != null:
		_ui_dirty = false
		_refresh_all(false)

func _on_room_updated(room_id: String) -> void:
	if current_room_id == room_id and room_panel != null and room_panel.visible:
		_refresh_room_panel()

func _on_game_reset() -> void:
	_clear_armed()
	_ui_dirty = false
	_menu_dirty = false
	_menu_refresh_cooldown = 0.0
	if quit_save_popup != null and quit_save_popup.visible:
		close_quit_save_failure()
		quit_cancel_requested.emit()
	_close_daily_popup()
	_close_offline_popup()
	_close_save_warning_popup()
	_daily_style_key = ""
	_speed_style_key = ""
	_clock_minute = -1
	_clients_tip_sig = ""
	_close_room_panel()
	if help_popup != null:
		help_popup.visible = false
	if menu_open or (menu_panel != null and menu_panel.visible):
		_set_menu_open(false)
	if world != null:
		world.reset_camera()
	_refresh_tab_styles()
	_refresh_all()
	_start_boutique_tutorial.call_deferred()

func _refresh_all(include_menu_rows: bool = true) -> void:
	if game == null or root == null:
		return
	_refresh_top_bar()
	if room_panel != null and room_panel.visible:
		if _room_panel_signature() != _room_panel_sig:
			_refresh_room_panel()
	if menu_open:
		if include_menu_rows:
			_refresh_confirm_panel()
			_refresh_tab_styles()
			_rebuild_menu_rows(true)
		else:
			_menu_dirty = true
	else:
		_menu_dirty = false

func _refresh_clock() -> void:
	if clock_label == null:
		return
	var t := Time.get_time_dict_from_system()
	var hour := int(t.get("hour", 0))
	var minute := int(t.get("minute", 0))
	var now_minute := hour * 60 + minute
	if now_minute == _clock_minute:
		return
	_clock_minute = now_minute
	clock_label.text = "%02d:%02d" % [hour, minute]
	# Passage de minuit : le revenu du jour repart de zéro même sans nouvelle opération.
	if game != null and not game.day_income_is_current():
		_refresh_top_bar()

func _refresh_clients() -> void:
	## Compteur de clients de la barre : clients dans l'atelier, file d'attente et satisfaction.
	if game == null or clients_label == null:
		return
	var client_count := game.customers.size()
	var queue_n := game.queue_occupancy()
	var sat_pct := int(round(game.satisfaction_ratio() * 100.0))
	var sig := "%d|%d|%d" % [client_count, queue_n, sat_pct]
	if sig == _clients_tip_sig:
		return
	_clients_tip_sig = sig
	clients_label.text = str(client_count)
	var client_word := "client" if client_count == 1 else "clients"
	clients_label.tooltip_text = "%d %s dans l'atelier · %d en file d'attente\nSatisfaction des clients : %d %%" % [client_count, client_word, queue_n, sat_pct]
	if plus_clients_btn != null:
		plus_clients_btn.tooltip_text = "%d %s dans l'atelier — ouvrir BOUTIQUE." % [client_count, client_word]

func _refresh_top_bar() -> void:
	## Barre supérieure unique : argent + revenu du jour, réputation (éclair) et
	## nombre de clients (personnes), niveau (diamant), horloge. Tout le reste passe par
	## les boutons « + » (menu) et « i » (aide, vitesse, cadeau).
	if game == null or money_label == null:
		return
	var money_txt := game.fmt_money(game.money)
	money_label.text = money_txt.trim_suffix(" €")
	money_label.tooltip_text = "Argent : " + money_txt
	var inc := game.current_day_income()
	var inc_abs := game.fmt_money(absf(inc)).trim_suffix(" €")
	var inc_sign := "+" if inc >= 0.0 else "-"
	income_label.text = inc_sign + inc_abs
	income_label.add_theme_color_override("font_color", C_BAR_INCOME if inc >= 0.0 else C_DANGER)
	income_label.tooltip_text = "Revenu du jour : %s%s (réparations, contrats et récompenses − achats et salaires)" % [inc_sign, inc_abs + " €"]
	if money_panel != null:
		money_panel.tooltip_text = "Argent : %s\nRevenu du jour : %s%s\nTouchez pour ouvrir les améliorations (boutique)." % [money_txt, inc_sign, inc_abs + " €"]
	rep_label.text = str(int(round(game.reputation)))
	rep_label.tooltip_text = "Réputation : %s" % game.fmt_rep(game.reputation)
	if plus_rep_btn != null:
		plus_rep_btn.tooltip_text = "Réputation %s — ouvrir CONTRATS." % game.fmt_rep(game.reputation)
	_refresh_clients()
	level_label.text = str(game.level)
	var level_bonus_pct := int(round(game.player_level_speed_bonus() * 100.0))
	if game.player_level_is_maxed():
		level_label.tooltip_text = "Niveau maximum %d — bonus permanent +%d %% vitesse de réparation (%d XP au total)" % [game.level, level_bonus_pct, game.xp]
	else:
		level_label.tooltip_text = "Niveau %d — bonus permanent +%d %% vitesse de réparation — %d / %d XP (%d XP avant le niveau %d)" % [game.level, level_bonus_pct, game.xp_progress_in_level(), TycoonGame.XP_PER_LEVEL, game.xp_remaining_in_level(), game.level + 1]
	if plus_level_btn != null:
		plus_level_btn.tooltip_text = "Niveau %d (+%d %% vitesse) — ouvrir CONTRATS." % [game.level, level_bonus_pct]
	if level_tip != null and level_tip.visible and _level_tip_zone != "":
		_show_level_tip(_level_tip_zone)
	_refresh_clock()
	var speed_key := str(game.time_multiplier)
	if speed_key != _speed_style_key:
		_speed_style_key = speed_key
		for m in [1, 2, 4]:
			if not speed_buttons.has(m):
				continue
			var b: Button = speed_buttons[m]
			var on := is_equal_approx(game.time_multiplier, float(m))
			_style_button(b, C_ORANGE if on else C_NAVY_BTN, C_ON_ACCENT if on else C_MUTED, C_WHITE_WARM if on else C_BTN_BORDER, 13, 10, 6)
	_refresh_daily_button()
	if menu_money_label != null:
		menu_money_label.text = game.fmt_money(game.money)

func _set_speed(mult: float) -> void:
	if game == null:
		return
	game.time_multiplier = mult
	_refresh_top_bar()

func _build_tutorial_overlay() -> void:
	tutorial_layer = Control.new()
	tutorial_layer.name = "TutorialLayer"
	tutorial_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tutorial_layer)
	tutorial_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tutorial_layer.visible = false
	tutorial_hint = PanelContainer.new()
	tutorial_hint.name = "TutorialHint"
	tutorial_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tutorial_hint.add_theme_stylebox_override("panel", _sb(C_PET_BUBBLE, C_PET_BLUE, 3, 14, 9.0, true))
	tutorial_hint.visible = false
	tutorial_layer.add_child(tutorial_hint)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 8)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tutorial_hint.add_child(hb)
	hb.add_child(HudGlyph.new("arrow_down", C_PET_ORANGE, 18.0))
	tutorial_label = _mk_label("", 13, Color(0.11, 0.23, 0.40), true)
	tutorial_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(tutorial_label)
	hb.add_child(HudGlyph.new("bolt", C_PET_BLUE, 16.0))
	tutorial_hand = PointingHand.new()
	tutorial_hand.name = "TutorialPointingHand"
	tutorial_layer.add_child(tutorial_hand)
	tutorial_hand.visible = false
	tutorial_hand.set_process(false)

func show_tutorial_pointer(target: Control, text: String, step: String = "custom") -> void:
	## Affiche la main pointeuse bleue et sa bulle sur une cible (panneau argent, etc.).
	if tutorial_layer == null or tutorial_hand == null or target == null:
		return
	tutorial_target = target
	_tutorial_step = step
	tutorial_label.text = text
	_tutorial_active = true
	_tutorial_elapsed = 0.0
	tutorial_layer.visible = true
	tutorial_hint.visible = true
	tutorial_hand.visible = true
	tutorial_hand.set_process(true)
	_place_tutorial.call_deferred()

func hide_tutorial_pointer(step: String = "") -> void:
	if step != "" and _tutorial_step != step:
		return
	_tutorial_active = false
	_tutorial_step = ""
	tutorial_target = null
	if tutorial_layer != null:
		tutorial_layer.visible = false
	if tutorial_hand != null:
		tutorial_hand.visible = false
		tutorial_hand.set_process(false)
	if tutorial_hint != null:
		tutorial_hint.visible = false

func _start_boutique_tutorial() -> void:
	if game == null or money_panel == null:
		return
	if menu_open or is_modal_open() or (room_panel != null and room_panel.visible):
		return
	show_tutorial_pointer(money_panel, "Touchez l'argent pour ouvrir les améliorations.", "boutique")

func _place_tutorial() -> void:
	if not _tutorial_active or tutorial_target == null or not is_instance_valid(tutorial_target) or tutorial_layer == null:
		return
	var origin := root.get_global_rect().position if root != null else Vector2.ZERO
	var gr := tutorial_target.get_global_rect()
	var tr := Rect2(gr.position - origin, gr.size)
	if tr.size.x <= 0.0 or tr.size.y <= 0.0:
		return
	var center := tr.get_center()
	var root_size := root.size if (root != null and root.size.x > 1.0) else Vector2(720.0, 1280.0)
	# Cible dans la barre du haut : la main se pose sous le panneau, sinon à droite de la cible.
	var top_target := tr.position.y < 120.0
	var hand_pos := Vector2(tr.end.x - 10.0, center.y + 24.0) - tutorial_hand.size * 0.5
	if top_target:
		hand_pos = Vector2(tr.end.x - 64.0, tr.end.y - 12.0)
	hand_pos.x = clampf(hand_pos.x, 4.0, root_size.x - tutorial_hand.size.x - 4.0)
	hand_pos.y = clampf(hand_pos.y, 72.0 if top_target else 140.0, root_size.y - tutorial_hand.size.y - 16.0)
	tutorial_hand.position = hand_pos
	if tutorial_hint != null and tutorial_label != null:
		var side_hint := tr.position.y >= 138.0 and tr.end.x < root_size.x * 0.52 and tr.position.y < 430.0
		var hint_w := 430.0
		var hx := clampf(center.x - hint_w * 0.5, 10.0, root_size.x - hint_w - 10.0)
		var hy := tr.position.y - 62.0
		var min_hy := 144.0
		if side_hint:
			hx = tr.end.x + 24.0
			hint_w = clampf(root_size.x - hx - 10.0, 280.0, 430.0)
			hy = clampf(tr.position.y + 2.0, 144.0, root_size.y - 120.0)
		else:
			if top_target:
				hy = tr.end.y + 104.0
				min_hy = 96.0
			elif hy < 148.0:
				hy = tr.end.y + 16.0
			hy = clampf(hy, min_hy, root_size.y - 120.0)
		tutorial_label.custom_minimum_size.x = hint_w - 76.0
		var hint_h := maxf(46.0, tutorial_hint.get_combined_minimum_size().y)
		tutorial_hint.position = Vector2(hx, hy)
		tutorial_hint.size = Vector2(hint_w, hint_h)
