class_name GameHUD
extends "res://scripts/hud_menu.gd"
## Interface du jeu en format vertical (base 720 × 1280) : barre supérieure, barre de navigation
## basse, aide, paramètres, statistiques, notifications, tutoriel et rafraîchissements.
## Les styles et l'état partagé sont dans hud_style.gd, les popups dans hud_popups.gd,
## le panneau de pièce dans hud_rooms.gd et le menu (lignes et cartes) dans hud_menu.gd.

const WEEKDAYS_FR := ["Dim.", "Lun.", "Mar.", "Mer.", "Jeu.", "Ven.", "Sam."]
const MONTHS_FR := ["", "janv.", "févr.", "mars", "avr.", "mai", "juin", "juil.", "août", "sept.", "oct.", "nov.", "déc."]

const ShopAudio := preload("res://scripts/shop_audio.gd")
var sound: ShopAudio

func setup(p_game: TycoonGame, p_world: ShopWorld) -> void:
	game = p_game
	world = p_world
	layer = 5
	sound = ShopAudio.new()
	sound.name = "ShopAudio"
	add_child(sound)
	sound.setup(game)
	root = Control.new()
	root.name = "HudRoot"
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_apply_safe_area()
	var vp := get_viewport()
	if vp != null and not vp.size_changed.is_connected(_apply_safe_area):
		vp.size_changed.connect(_apply_safe_area)
	_build_top_bar()
	_build_bottom_nav()
	_build_help_popup()
	_build_room_panel()
	_build_menu()
	_build_settings_panel()
	_build_stats_panel()
	_build_level_page()
	_build_modals()
	_build_level_tip()
	_build_tutorial_overlay()
	# Toasts construits en dernier : ils restent visibles au-dessus des menus, panneaux et modales.
	# Leurs panneaux ignorent la souris pour laisser passer les clics.
	_build_toasts()
	game.toast_requested.connect(_on_toast)
	game.toast_card_requested.connect(_on_toast_card)
	game.save_recovery_required.connect(_on_save_recovery_required)
	game.state_changed.connect(_on_state_changed)
	game.repair_paid.connect(_pulse_income.unbind(6))
	game.delivery_paid.connect(_pulse_income.unbind(1))
	game.room_updated.connect(_on_room_updated)
	game.game_reset.connect(_on_game_reset)
	game.offline_report.connect(_on_offline_report)
	_refresh_all()
	_start_boutique_tutorial()

func _notification(what: int) -> void:
	## La zone sûre Android peut être communiquée après le premier affichage ou à la reprise.
	if what == NOTIFICATION_APPLICATION_RESUMED:
		_apply_safe_area.call_deferred()

static func safe_area_insets(window_size: Vector2i, window_pos: Vector2i, safe: Rect2i, visible_size: Vector2) -> Vector4:
	## Marge (gauche, haut, droite, bas) en unités logiques du HUD à partir de la zone sûre
	## exprimée en pixels de l'écran. Zéro si la zone est absente ou incohérente.
	if window_size.x <= 0 or window_size.y <= 0 or safe.size.x <= 0 or safe.size.y <= 0 or visible_size.x <= 0.0 or visible_size.y <= 0.0:
		return Vector4.ZERO
	var sx := visible_size.x / float(window_size.x)
	var sy := visible_size.y / float(window_size.y)
	var rel := Rect2(safe.position - window_pos, safe.size)
	var w := float(window_size.x)
	var h := float(window_size.y)
	return Vector4(
		clampf(rel.position.x * sx, 0.0, visible_size.x * 0.5),
		clampf(rel.position.y * sy, 0.0, visible_size.y * 0.5),
		clampf((w - rel.end.x) * sx, 0.0, visible_size.x * 0.5),
		clampf((h - rel.end.y) * sy, 0.0, visible_size.y * 0.5))

static func corner_guard_insets(insets: Vector4, corner: float) -> Vector4:
	## Coins arrondis de l'écran : non exposés par DisplayServer, garde minimale sur les 4 côtés.
	return Vector4(maxf(insets.x, corner), maxf(insets.y, corner), maxf(insets.z, corner), maxf(insets.w, corner))

func _display_safe_insets() -> Vector4:
	## Zone sûre réelle de l'écran en unités logiques : Android/iOS uniquement, zéro sur desktop.
	## Inclut la garde des coins arrondis (MOBILE_CORNER_INSET) sur les 4 côtés.
	if not is_inside_tree():
		return Vector4.ZERO
	var visible_size := get_viewport().get_visible_rect().size
	if safe_area_override.size.x > 0 and safe_area_override.size.y > 0:
		var ov_win := safe_area_window if safe_area_window.x > 0 and safe_area_window.y > 0 else Vector2i(visible_size)
		return corner_guard_insets(safe_area_insets(ov_win, Vector2i.ZERO, safe_area_override, visible_size), MOBILE_CORNER_INSET)
	if not OS.has_feature("mobile"):
		return Vector4.ZERO
	return corner_guard_insets(safe_area_insets(DisplayServer.window_get_size(), DisplayServer.window_get_position(), DisplayServer.get_display_safe_area(), visible_size), MOBILE_CORNER_INSET)

func _apply_safe_area() -> void:
	## Rétrécit la racine du HUD pour garder l'interface hors de l'encoche et des barres système.
	safe_insets = _display_safe_insets()
	if root == null:
		return
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.offset_left = safe_insets.x
	root.offset_top = safe_insets.y
	root.offset_right = -safe_insets.z
	root.offset_bottom = -safe_insets.w
	_layout_toasts.call_deferred()

func _bar_panel_sb() -> StyleBoxFlat:
	## Panneau bleu pétrole arrondi de la barre supérieure (fin liseré plus clair).
	var sb := _sb(Color.TRANSPARENT, C_BAR_PANEL_EDGE, 0, 0, 0.0)
	sb.border_width_left = 1
	sb.border_color = C_BAR_PANEL_EDGE
	sb.content_margin_left = 11.0
	sb.content_margin_right = 11.0
	sb.content_margin_top = 4.0
	sb.content_margin_bottom = 4.0
	return sb

func _bar_glyph(kind: String, height: float, color: Color, node_name: String = "") -> Control:
	## Icône vectorielle procédurale de la barre supérieure (aucune texture externe).
	var glyph := HudGlyph.new(kind, color, height)
	glyph.name = "Icon_" + kind if node_name == "" else node_name
	return glyph

func _bar_value_label(text: String, size: int, color: Color) -> Label:
	## Chiffre de la barre supérieure : gras, contour sombre discret, comme les compteurs du jeu.
	var l := _mk_bold_label(text, size, color)
	l.add_theme_constant_override("outline_size", 0)
	l.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return l

func _build_gear_button() -> Button:
	## Engrenage bleu pétrole de la barre supérieure (liseré plus clair, glyphe blanc) : gestion de la partie.
	var btn := Button.new()
	btn.name = "SettingsButton"
	btn.tooltip_text = "Gestion de la partie — enregistrer ou réinitialiser"
	btn.custom_minimum_size = Vector2(54.0, 54.0)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.pressed.connect(_toggle_settings_panel)
	var bg := C_BAR_GEAR
	var edge := C_BAR_GEAR_EDGE
	var normal := _btn_sb(bg, edge, true, 0.0, 0.0, 14)
	normal.set_border_width_all(1)
	btn.add_theme_stylebox_override("normal", normal)
	var hover := _btn_sb(bg.lightened(0.12), edge, true, 0.0, 0.0, 14)
	hover.set_border_width_all(1)
	btn.add_theme_stylebox_override("hover", hover)
	var pressed := _btn_sb(bg.darkened(0.14), edge, true, 0.0, 0.0, 14)
	pressed.set_border_width_all(1)
	btn.add_theme_stylebox_override("pressed", pressed)
	var focus := _btn_sb(bg, C_WHITE_WARM, true, 0.0, 0.0, 14)
	focus.set_border_width_all(3)
	btn.add_theme_stylebox_override("focus", focus)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.add_child(center)
	var icon := HudGlyph.new("gear", C_WHITE, 32.0)
	icon.name = "Icon_gear"
	icon.hole_color = bg
	center.add_child(icon)
	return btn

## Barre de navigation basse : [clé, libellé, icône, info-bulle].
const NAV_ITEMS := [
	["build", "Construction", "nav_build", "Construire et améliorer les établis (onglet ÉTABLIS)"],
	["shop", "Boutique", "nav_shop", "Améliorer la boutique (onglet BOUTIQUE)"],
	["staff", "Employés", "nav_staff", "Ouvrir la fiche de la pièce où embaucher (Accueil ou Atelier principal)"],
	["contracts", "Contrats", "nav_contracts", "Voir les missions et les contrats (onglet CONTRATS)"],
	["stats", "Statistiques", "nav_stats", "Afficher les statistiques de la partie"],
	["tools", "Équipements", "nav_cart", "Acheter formations et outils (onglet ÉQUIPEMENTS)"],
]
const NAV_ITEM_KEYS := ["build", "shop", "staff", "contracts", "stats", "tools"]

func _nav_button_sb(active: bool, state: String = "normal") -> StyleBoxFlat:
	## Fond d'un bouton de la barre basse : carré bleu nuit, actif surligné turquoise à liseré bas clair.
	var bg := C_NAV_BTN_ACTIVE if active else C_NAV_BTN
	var edge := C_NAV_BTN_EDGE_ACTIVE if active else C_NAV_BTN_EDGE
	match state:
		"hover":
			bg = bg.lightened(0.10)
		"pressed":
			bg = bg.darkened(0.14)
	var sb := _sb(bg, edge, 0, 12, 0.0)
	if active:
		sb.border_width_bottom = 3
	return sb

func _style_nav_button(btn: Button, active: bool) -> void:
	btn.add_theme_stylebox_override("normal", _nav_button_sb(active, "normal"))
	btn.add_theme_stylebox_override("hover", _nav_button_sb(active, "hover"))
	btn.add_theme_stylebox_override("pressed", _nav_button_sb(active, "pressed"))
	btn.add_theme_stylebox_override("hover_pressed", _nav_button_sb(active, "pressed"))
	var focus_sb := _nav_button_sb(active, "normal")
	focus_sb.border_color = C_CYAN_SOFT
	focus_sb.set_border_width_all(1)
	btn.add_theme_stylebox_override("focus", focus_sb)

func _build_bottom_nav() -> void:
	## Barre de navigation basse permanente : six boutons carrés bleu nuit à icône colorée et
	## libellé blanc (Construction → ÉTABLIS, Boutique → BOUTIQUE, Employés → fiche de la pièce
	## du personnel, Contrats → CONTRATS avec pastille du nombre de contrats en cours,
	## Statistiques → panneau STATISTIQUES, Équipements → ÉQUIPEMENTS). Un second appui referme.
	var base := Panel.new()
	base.name = "NavigationBackground"
	base.mouse_filter = Control.MOUSE_FILTER_STOP
	base.add_theme_stylebox_override("panel", _sb(C_NAV_BTN, C_BAR_PANEL_EDGE, 1, 19, 0.0, true))
	root.add_child(base)
	_place(base, Control.PRESET_BOTTOM_WIDE, 7, -(NAV_BOTTOM_MARGIN + NAV_BAR_HEIGHT + 5), -7, -NAV_BOTTOM_MARGIN + 5)
	bottom_nav = HBoxContainer.new()
	bottom_nav.name = "BottomNav"
	bottom_nav.add_theme_constant_override("separation", 3)
	bottom_nav.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(bottom_nav)
	_place(bottom_nav, Control.PRESET_BOTTOM_WIDE, 12, -(NAV_BOTTOM_MARGIN + NAV_BAR_HEIGHT), -12, -NAV_BOTTOM_MARGIN)
	for raw_item in NAV_ITEMS:
		var key := str(raw_item[0])
		var btn := Button.new()
		btn.name = "Nav_" + key
		btn.custom_minimum_size = Vector2(0.0, NAV_BAR_HEIGHT)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		btn.tooltip_text = str(raw_item[3])
		btn.pressed.connect(_on_nav_pressed.bind(key))
		_style_nav_button(btn, false)
		bottom_nav.add_child(btn)
		nav_buttons[key] = btn
		var icon_wrap := CenterContainer.new()
		icon_wrap.name = "IconWrap"
		icon_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_wrap.set_anchors_preset(Control.PRESET_TOP_WIDE)
		icon_wrap.offset_left = 0.0
		icon_wrap.offset_right = 0.0
		icon_wrap.offset_top = 8.0
		icon_wrap.offset_bottom = 51.0
		btn.add_child(icon_wrap)
		var icon := NavIcon.new(str(raw_item[2]), 36.0)
		icon.name = "NavIcon"
		icon_wrap.add_child(icon)
		var lbl := _mk_bold_label(str(raw_item[1]), 14, C_NAV_TEXT)
		lbl.name = "NavLabel"
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		lbl.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		lbl.offset_left = 2.0
		lbl.offset_right = -2.0
		lbl.offset_top = -31.0
		lbl.offset_bottom = -10.0
		btn.add_child(lbl)
		if key == "contracts":
			contracts_badge = PanelContainer.new()
			contracts_badge.name = "ContractsBadge"
			contracts_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			var bsb := _sb(C_NAV_BADGE, C_NAV_BADGE_EDGE, 2, 14, 0.0, false)
			bsb.shadow_color = Color(0.0, 0.0, 0.0, 0.30)
			bsb.shadow_size = 3
			bsb.shadow_offset = Vector2(0, 1)
			contracts_badge.add_theme_stylebox_override("panel", bsb)
			contracts_badge.custom_minimum_size = Vector2(28.0, 28.0)
			contracts_badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
			contracts_badge.offset_left = -33.0
			contracts_badge.offset_top = -12.0
			contracts_badge.offset_right = -5.0
			contracts_badge.offset_bottom = 16.0
			contracts_badge.visible = false
			btn.add_child(contracts_badge)
			contracts_badge_label = _mk_bold_label("0", 15, C_WHITE)
			contracts_badge_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			contracts_badge_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			contracts_badge.add_child(contracts_badge_label)
	_refresh_bottom_nav()

func _nav_staff_room_id() -> String:
	## Pièce où s'embauche le personnel : l'Atelier principal (techniciens) une fois construit,
	## sinon l'Accueil (accueil & caissiers + techniciens hybrides).
	return "main_workshop" if (game != null and game.unlocked_rooms.has("main_workshop")) else "reception"

func _on_nav_pressed(key: String) -> void:
	## Clic sur un bouton de la barre basse : ouvre le panneau visé, ou le referme s'il est déjà
	## ouvert sur cette cible.
	if game == null or is_modal_open():
		return
	sound.play("click")
	hide_tutorial_pointer()
	match key:
		"build":
			_nav_toggle_menu_tab("workbenches")
		"shop":
			_nav_toggle_menu_tab("shop")
		"contracts":
			_nav_toggle_menu_tab("contracts")
		"tools":
			_nav_toggle_menu_tab("tools")
		"staff":
			var rid := _nav_staff_room_id()
			if room_panel != null and room_panel.visible and _show_staff and current_room_id == rid:
				_close_room_panel()
			else:
				open_room(rid, true)
		"stats":
			_toggle_stats_panel()
	_refresh_bottom_nav()

func _nav_toggle_menu_tab(tab: String) -> void:
	if menu_open and menu_panel != null and menu_panel.visible and active_tab == tab:
		_set_menu_open(false)
	else:
		_open_menu_tab(tab)

func _refresh_bottom_nav() -> void:
	## Pastille rouge des contrats en cours et surbrillance du bouton dont le panneau est ouvert.
	if bottom_nav == null or game == null:
		return
	var active_contracts: int = game.contracts_active.size()
	if contracts_badge != null:
		contracts_badge.visible = active_contracts > 0
		if contracts_badge_label != null:
			contracts_badge_label.text = str(active_contracts)
	var menu_visible: bool = menu_open and menu_panel != null and menu_panel.visible
	var flags := {
		"build": menu_visible and active_tab == "workbenches",
		"shop": menu_visible and active_tab == "shop",
		"staff": room_panel != null and room_panel.visible and _show_staff and current_room_id == _nav_staff_room_id(),
		"contracts": menu_visible and active_tab == "contracts",
		"stats": stats_open and stats_panel != null and stats_panel.visible,
		"tools": menu_visible and active_tab == "tools",
	}
	var key := ""
	for k in NAV_ITEM_KEYS:
		key += "1" if bool(flags.get(k, false)) else "0"
	if key == _nav_state_key:
		return
	_nav_state_key = key
	for k in NAV_ITEM_KEYS:
		if nav_buttons.has(k):
			_style_nav_button(nav_buttons[k] as Button, bool(flags.get(k, false)))

func _build_top_bar() -> void:
	## Une barre commune laisse la vue libre entre les groupes de compteurs.
	top_bar = PanelContainer.new()
	top_bar.name = "TopBar"
	var top_style := _sb(C_BAR_PANEL, C_BAR_PANEL_EDGE, 1, 18, 0.0, true)
	top_style.content_margin_right = 10.0
	top_bar.add_theme_stylebox_override("panel", top_style)
	top_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(top_bar)
	_place(top_bar, Control.PRESET_TOP_WIDE, 8, 8, -8, 94)
	var bar := HBoxContainer.new()
	bar.name = "PetTopBar"
	bar.add_theme_constant_override("separation", 6)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_bar.add_child(bar)

	# ── Niveau et progression ──
	level_panel = Control.new()
	level_panel.name = "LevelBadge"
	level_panel.custom_minimum_size = Vector2(88, 86)
	level_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	level_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	level_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	level_panel.mouse_entered.connect(_on_level_chip_entered)
	level_panel.mouse_exited.connect(_hide_level_tip)
	level_panel.gui_input.connect(_on_level_chip_input)
	level_chip = level_panel
	bar.add_child(level_panel)
	xp_ring = XpRingBadge.new(60.0)
	xp_ring.name = "XpRing"
	xp_ring.show_number = false
	xp_ring.position = Vector2(14, 3)
	xp_ring.size = Vector2(60, 60)
	xp_ring.tooltip_text = "Niveau 1 — progression d'expérience"
	xp_ring.mouse_entered.connect(_on_level_chip_entered)
	xp_ring.mouse_exited.connect(_hide_level_tip)
	xp_ring.pressed.connect(_toggle_level_page)
	level_panel.add_child(xp_ring)
	level_label = _mk_bold_label("1", 29, C_BADGE_GOLD)
	level_label.name = "LevelLabel"
	level_label.position = Vector2(14, 3)
	level_label.size = Vector2(60, 60)
	level_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	level_label.add_theme_constant_override("outline_size", 6)
	level_label.add_theme_color_override("font_outline_color", Color(0.075, 0.140, 0.250, 0.95))
	level_panel.add_child(level_label)
	var ribbon_lbl := _mk_label("Niveau", 14, C_BAR_MUTED)
	ribbon_lbl.name = "LevelRibbonLabel"
	ribbon_lbl.position = Vector2(0, 60)
	ribbon_lbl.size = Vector2(88, 20)
	ribbon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_panel.add_child(ribbon_lbl)

	# ── Panneau argent : pièce + argent, graphique + revenu du jour ──
	money_panel = PanelContainer.new()
	money_panel.name = "MoneyPanel"
	money_panel.add_theme_stylebox_override("panel", _bar_panel_sb())
	money_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	money_panel.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	money_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	money_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	money_panel.size_flags_stretch_ratio = 1.52
	money_panel.custom_minimum_size.y = 82.0
	money_panel.gui_input.connect(_on_money_panel_input)
	bar.add_child(money_panel)
	var mv := VBoxContainer.new()
	mv.name = "MoneyRows"
	mv.add_theme_constant_override("separation", 0)
	mv.alignment = BoxContainer.ALIGNMENT_CENTER
	mv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	money_panel.add_child(mv)
	var mrow := HBoxContainer.new()
	mrow.add_theme_constant_override("separation", 8)
	mrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mv.add_child(mrow)
	mrow.add_child(_bar_glyph("coin", 32.0, C_BAR_INCOME, "Icon_coin"))
	money_label = _bar_value_label("0", 30, C_WHITE)
	money_label.name = "MoneyLabel"
	mrow.add_child(money_label)
	var irow := HBoxContainer.new()
	irow.add_theme_constant_override("separation", 6)
	irow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mv.add_child(irow)
	irow.add_child(_bar_glyph("balance", 26.0, C_BAR_INCOME, "Icon_balance"))
	income_label = _bar_value_label("+0", 20, C_BAR_INCOME)
	income_label.name = "IncomeLabel"
	irow.add_child(income_label)
	var per_day := _mk_label("/ jour", 16, C_BAR_MUTED)
	per_day.name = "IncomePerDayLabel"
	per_day.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	irow.add_child(per_day)

	# ── Panneau central : étoile (réputation) et clients (personnes) ──
	gauge_panel = PanelContainer.new()
	gauge_panel.name = "GaugePanel"
	gauge_panel.add_theme_stylebox_override("panel", _bar_panel_sb())
	gauge_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	gauge_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gauge_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gauge_panel.size_flags_stretch_ratio = 1.0
	bar.add_child(gauge_panel)
	var gv := VBoxContainer.new()
	gv.name = "GaugeRows"
	gv.add_theme_constant_override("separation", 1)
	gv.alignment = BoxContainer.ALIGNMENT_CENTER
	gv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gauge_panel.add_child(gv)
	var grow1 := HBoxContainer.new()
	grow1.add_theme_constant_override("separation", 8)
	grow1.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gv.add_child(grow1)
	var star_icon := _bar_glyph("star", 31.0, C_BAR_GOLD, "Icon_star")
	star_icon.custom_minimum_size.x = 44.0
	grow1.add_child(star_icon)
	rep_label = _bar_value_label("0", 28, C_WHITE)
	rep_label.name = "RepLabel"
	rep_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grow1.add_child(rep_label)
	var grow2 := HBoxContainer.new()
	grow2.add_theme_constant_override("separation", 8)
	grow2.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gv.add_child(grow2)
	var people_icon := _bar_glyph("people", 27.0, C_BAR_PEOPLE, "Icon_people")
	people_icon.custom_minimum_size.x = 44.0
	grow2.add_child(people_icon)
	clients_label = _bar_value_label("0", 23, C_WHITE)
	clients_label.name = "ClientsLabel"
	clients_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grow2.add_child(clients_label)

	# ── Panneau horloge : pastille orange + heure, date du jour en dessous ──
	clock_panel = PanelContainer.new()
	clock_panel.name = "ClockPanel"
	clock_panel.add_theme_stylebox_override("panel", _bar_panel_sb())
	clock_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clock_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	clock_panel.size_flags_stretch_ratio = 1.13
	clock_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	bar.add_child(clock_panel)
	var cv := VBoxContainer.new()
	cv.name = "ClockRows"
	cv.add_theme_constant_override("separation", 0)
	cv.alignment = BoxContainer.ALIGNMENT_CENTER
	cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	clock_panel.add_child(cv)
	var crow := HBoxContainer.new()
	crow.name = "ClockRow"
	crow.add_theme_constant_override("separation", 8)
	crow.alignment = BoxContainer.ALIGNMENT_CENTER
	crow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cv.add_child(crow)
	crow.add_child(_bar_glyph("clock_filled", 26.0, C_BAR_ORANGE, "Icon_clock"))
	clock_label = _bar_value_label("00:00", 28, C_WHITE)
	clock_label.name = "ClockLabel"
	crow.add_child(clock_label)
	date_label = _mk_label("", 16, C_BAR_MUTED)
	date_label.name = "DateLabel"
	date_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cv.add_child(date_label)

	# ── Engrenage bleu vif (gestion de la partie, aide) tout à droite ──
	settings_button = _build_gear_button()
	bar.add_child(settings_button)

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
	var origin := root.get_global_rect().position if root != null else Vector2.ZERO
	var bar_rect := top_bar.get_global_rect()
	var view_w := root.size.x if root != null and root.size.x > 1.0 else 720.0
	# Largeur utile du panneau (marge interne, bordure) + marge droite de l'en-tête.
	var max_x := maxf(8.0, view_w - LEVEL_TIP_TEXT_WIDTH - 34.0)
	var tip_x := clampf(level_chip.get_global_rect().position.x - origin.x, 8.0, max_x)
	level_tip.position = Vector2(tip_x, bar_rect.end.y - origin.y + 26.0)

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
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		level_panel.accept_event()
		_toggle_level_page()

# ───────────────────────────── Aide / infos (bouton AIDE de GESTION DE LA PARTIE) ─────────────────────────────

func _set_help_popup_open(open: bool) -> void:
	## Ouvre ou ferme l'aide ; un clic hors du panneau la referme aussi (voir _unhandled_input).
	if help_popup == null:
		return
	if open:
		_hide_level_tip()
		hide_tutorial_pointer()
	help_popup.visible = open

func _close_help_popup() -> void:
	_set_help_popup_open(false)

func _build_help_popup() -> void:
	## Panneau ouvert par le bouton AIDE de GESTION DE LA PARTIE : commandes, vitesse
	## ×1/×2/×4, cadeau du jour et recentrage caméra. Rien de tout cela
	## n'est affiché en permanence.
	help_popup = PanelContainer.new()
	help_popup.name = "HelpPopup"
	help_popup.add_theme_stylebox_override("panel", _sb(C_BAR_PANEL, Color(0.22, 0.32, 0.48, 0.95), 2, 14, 10.0, true))
	help_popup.mouse_filter = Control.MOUSE_FILTER_STOP
	help_popup.visible = false
	root.add_child(help_popup)
	_place(help_popup, Control.PRESET_TOP_WIDE, 10, 122, -10, 122)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	help_popup.add_child(vb)
	var head := HBoxContainer.new()
	head.name = "HelpHeader"
	head.add_theme_constant_override("separation", 8)
	vb.add_child(head)
	var help_title := _mk_label("AIDE", 15, C_PET_GOLD)
	help_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	help_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(help_title)
	head.add_child(_mk_close_button("HelpCloseButton", "Fermer l'aide", _close_help_popup))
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
	_close_settings_panel()
	_close_level_page()
	_close_stats_panel()
	_set_help_popup_open(true)
	_refresh_top_bar()

func _toggle_help_popup() -> void:
	if help_popup == null:
		return
	if help_popup.visible:
		_close_help_popup()
		return
	_open_help_popup()

# ───────────────────────────── Paramètres ─────────────────────────────

func _build_settings_panel() -> void:
	## Panneau « GESTION DE LA PARTIE » (bouton engrenage) : enregistrer la partie, réinitialiser
	## la partie avec sa confirmation dédiée (ANNULER / EFFACER ET RECOMMENCER).
	settings_panel = PanelContainer.new()
	settings_panel.name = "SettingsPanel"
	settings_panel.add_theme_stylebox_override("panel", _sb(C_MGMT_BG, C_MGMT_BORDER, 2, 16, 16.0, true))
	settings_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(settings_panel)
	_place(settings_panel, Control.PRESET_TOP_WIDE, 12, 142, -12, 142)
	settings_panel.visible = false
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	settings_panel.add_child(vb)
	var header := HBoxContainer.new()
	header.name = "SettingsHeader"
	header.add_theme_constant_override("separation", 8)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(header)
	header.add_child(HudGlyph.new("gear", C_MGMT_TEXT, 19.0))
	var title := _mk_bold_label("GESTION DE LA PARTIE", 16, C_MGMT_TEXT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(title)
	header.add_child(_mk_close_button("SettingsCloseButton", "Fermer la gestion de la partie", _close_settings_panel))
	vb.add_child(_mgmt_separator(9.0, 1.0))
	var settings_body := VBoxContainer.new()
	settings_body.name = "SettingsBody"
	settings_body.add_theme_constant_override("separation", 0)
	vb.add_child(settings_body)
	var save_row := _build_settings_action_row("SettingsSaveButton", "save", C_TILE_SAVE_BG, C_TILE_SAVE, "Enregistrer la partie", "Enregistre votre progression actuelle.", "ENREGISTRER", false, _on_settings_save_pressed)
	settings_body.add_child(save_row[0] as Control)
	settings_save_button = save_row[1] as Button
	settings_body.add_child(_mgmt_separator(0.0, 0.0))
	var reset_row := _build_settings_action_row("SettingsResetButton", "alert", C_TILE_RESET_BG, C_TILE_RESET, "Réinitialiser la partie", "Supprime la progression et démarre une nouvelle partie.", "RÉINITIALISER", true, _on_settings_reset_pressed)
	settings_reset_card = reset_row[0] as PanelContainer
	settings_reset_button = reset_row[1] as Button
	settings_body.add_child(settings_reset_card)
	settings_body.add_child(_mgmt_separator(0.0, 0.0))
	var help_row := _build_settings_action_row("InfoButton", "info", C_TILE_HELP_BG, C_TILE_HELP, "Aide et commandes", "Commandes, vitesse du jeu, cadeau du jour et recentrer la caméra.", "AIDE", false, _on_settings_help_pressed)
	settings_body.add_child(help_row[0] as Control)
	info_button = help_row[1] as Button
	settings_body.add_child(_mgmt_separator(0.0, 0.0))
	_build_sound_row(settings_body)
	# Confirmation de suppression : carte dédiée sous la carte, visible une fois RÉINITIALISER pressé.
	settings_confirm_slot = MarginContainer.new()
	settings_confirm_slot.name = "SettingsConfirmSlot"
	settings_confirm_slot.add_theme_constant_override("margin_top", 14)
	settings_confirm_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	settings_confirm_slot.visible = false
	vb.add_child(settings_confirm_slot)
	settings_confirm_panel = PanelContainer.new()
	settings_confirm_panel.name = "SettingsConfirmPanel"
	settings_confirm_panel.add_theme_stylebox_override("panel", _sb(C_MGMT_BG, C_MGMT_DANGER_BORDER, 2, 14, 14.0, false))
	settings_confirm_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	settings_confirm_slot.add_child(settings_confirm_panel)
	var cvb := VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 12)
	settings_confirm_panel.add_child(cvb)
	var ctexts := VBoxContainer.new()
	ctexts.add_theme_constant_override("separation", 7)
	ctexts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cvb.add_child(ctexts)
	var crow := HBoxContainer.new()
	crow.add_theme_constant_override("separation", 8)
	crow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctexts.add_child(crow)
	crow.add_child(HudGlyph.new("alert", C_MGMT_DANGER_TEXT, 20.0))
	var confirm_title := _mk_bold_label("Réinitialiser la partie ?", 17, C_MGMT_TEXT)
	confirm_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	confirm_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	crow.add_child(confirm_title)
	ctexts.add_child(_mk_label("Attention : cette opération effacera votre progression actuelle et démarrera une nouvelle partie.", 13, C_MGMT_TEXT, true))
	ctexts.add_child(_mk_bold_label("Cette action est irréversible.", 13, C_MGMT_DANGER_TEXT))
	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 10)
	btn_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cvb.add_child(btn_row)
	settings_reset_cancel_button = Button.new()
	settings_reset_cancel_button.name = "SettingsResetCancelButton"
	settings_reset_cancel_button.text = "ANNULER"
	settings_reset_cancel_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_reset_cancel_button.custom_minimum_size = Vector2(0, 40)
	settings_reset_cancel_button.tooltip_text = "Annuler la réinitialisation"
	_style_mgmt_button(settings_reset_cancel_button, C_MGMT_SLATE, 13, 10, 9)
	settings_reset_cancel_button.pressed.connect(_cancel_settings_armed)
	btn_row.add_child(settings_reset_cancel_button)
	settings_confirm_ok = Button.new()
	settings_confirm_ok.name = "SettingsResetConfirmButton"
	settings_confirm_ok.text = "EFFACER ET RECOMMENCER"
	settings_confirm_ok.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings_confirm_ok.custom_minimum_size = Vector2(0, 40)
	settings_confirm_ok.tooltip_text = "Effacer la progression et recommencer"
	_style_mgmt_button(settings_confirm_ok, C_MGMT_RED_CONFIRM, 13, 10, 9)
	settings_confirm_ok.pressed.connect(_confirm_settings_reset)
	btn_row.add_child(settings_confirm_ok)
	_refresh_settings_armed()

func _style_mgmt_button(btn: Button, bg: Color, font_size: int, pad_x: float, pad_y: float) -> void:
	## Bouton du panneau GESTION DE LA PARTIE : le fond s'assombrit au survol, à l'appui et au
	## focus (texte blanc toujours >= 4,5:1), liseré cyan clair au focus clavier.
	var pad_style := _btn_sb(bg, Color(0, 0, 0, 0), false, pad_x, pad_y, 8)
	btn.add_theme_stylebox_override("normal", pad_style)
	btn.add_theme_stylebox_override("hover", _btn_sb(bg.darkened(0.12), Color(0, 0, 0, 0), false, pad_x, pad_y, 8))
	btn.add_theme_stylebox_override("pressed", _btn_sb(bg.darkened(0.24), Color(0, 0, 0, 0), false, pad_x, pad_y, 8))
	btn.add_theme_stylebox_override("focus", _btn_sb(bg.darkened(0.08), C_CYAN_SOFT, true, pad_x, pad_y, 8))
	btn.add_theme_stylebox_override("disabled", _btn_sb(Color(0.15, 0.21, 0.31, 0.95), Color(0.28, 0.38, 0.52), true, pad_x, pad_y, 8))
	for color_key in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		btn.add_theme_color_override(color_key, C_WHITE)
	btn.add_theme_color_override("font_disabled_color", Color(0.88, 0.92, 0.98))
	btn.add_theme_font_size_override("font_size", font_size)

func _mgmt_separator(top: float, bottom: float) -> MarginContainer:
	## Filet horizontal fin (séparateurs bleu clair du panneau GESTION DE LA PARTIE).
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", int(round(top)))
	m.add_theme_constant_override("margin_bottom", int(round(bottom)))
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var line := ColorRect.new()
	line.color = C_MGMT_LINE
	line.custom_minimum_size = Vector2(0, 1)
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(line)
	return m

func _build_sound_row(parent: Container) -> void:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = 56
	row.add_theme_constant_override("separation", 16)
	parent.add_child(row)
	row.add_child(_mk_bold_label("Effets sonores", 16, C_MGMT_TEXT))
	var slider := HSlider.new()
	slider.name = "EffectsVolume"
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.custom_minimum_size.y = 40
	slider.step = 5
	slider.value = sound.volume
	row.add_child(slider)
	var mute := Button.new()
	mute.name = "SoundMute"
	mute.custom_minimum_size = Vector2(102, 40)
	mute.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_button(mute, C_NAVY_BTN, C_BAR_INCOME, C_BTN_BORDER, 15)
	row.add_child(mute)
	var refresh := func():
		slider.set_value_no_signal(sound.volume)
		mute.text = "Muet" if sound.volume == 0 else "%d %%" % sound.volume
		mute.tooltip_text = "Réactiver le son" if sound.volume == 0 else "Couper le son"
	refresh.call()
	mute.pressed.connect(func():
		sound.toggle_mute()
		refresh.call()
		sound.play("click"))
	slider.value_changed.connect(func(value: float):
		sound.set_volume(int(value))
		refresh.call()
		sound.play("click"))
	slider.drag_ended.connect(func(changed: bool):
		if changed:
			sound.play("click"))

func _build_settings_action_row(node_name: String, glyph_kind: String, tile_bg: Color, glyph_color: Color, title: String, subtitle: String, button_text: String, danger: bool, action: Callable) -> Array:
	## Ligne de la gestion de partie : tuile d'icône, titre + sous-titre, bouton à droite.
	var card := PanelContainer.new()
	card.name = node_name + "Row"
	var row_sb := StyleBoxFlat.new()
	row_sb.bg_color = Color(0, 0, 0, 0)
	row_sb.content_margin_left = 2.0
	row_sb.content_margin_right = 2.0
	row_sb.content_margin_top = 12.0
	row_sb.content_margin_bottom = 12.0
	card.add_theme_stylebox_override("panel", row_sb)
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	card.gui_input.connect(_on_settings_row_body_input.bind(action))
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(hb)
	var tile := PanelContainer.new()
	tile.custom_minimum_size = Vector2(42, 42)
	tile.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_theme_stylebox_override("panel", _sb(tile_bg, Color(0, 0, 0, 0), 0, 11, 0.0, false))
	var glyph := HudGlyph.new(glyph_kind, glyph_color, 21.0)
	glyph.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	glyph.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	tile.add_child(glyph)
	hb.add_child(tile)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 2)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(left)
	left.add_child(_mk_bold_label(title, 16, C_MGMT_TEXT))
	left.add_child(_mk_label(subtitle, 12, C_MGMT_SUB))
	var btn := Button.new()
	btn.name = node_name
	btn.text = button_text
	btn.custom_minimum_size = Vector2(126, 36)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.tooltip_text = title
	if danger:
		_style_mgmt_button(btn, C_MGMT_RED, 12, 12, 7)
	else:
		_style_mgmt_button(btn, C_MGMT_BLUE, 12, 12, 7)
	btn.pressed.connect(action)
	hb.add_child(btn)
	return [card, btn]

func _on_settings_row_body_input(event: InputEvent, action: Callable) -> void:
	## Toute la ligne réagit au toucher, comme les lignes du menu AMÉLIORATIONS.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		if is_inside_tree():
			get_viewport().set_input_as_handled()
		if action.is_valid():
			action.call()

func _toggle_settings_panel() -> void:
	if settings_open:
		_close_settings_panel()
	else:
		_open_settings_panel()

func _open_settings_panel() -> void:
	if settings_panel == null or is_modal_open():
		return
	_hide_level_tip()
	hide_tutorial_pointer()
	_close_help_popup()
	if menu_open or (menu_panel != null and menu_panel.visible):
		_set_menu_open(false)
	if current_room_id != "" or (room_panel != null and room_panel.visible):
		_close_room_panel()
	_close_level_page()
	_close_stats_panel()
	_cancel_settings_armed()
	settings_open = true
	settings_panel.visible = true
	if world != null:
		world.input_locked = blocks_world_input()
	if settings_save_button != null and is_inside_tree():
		settings_save_button.grab_focus()

func _close_settings_panel() -> void:
	var was_open: bool = settings_open or (settings_panel != null and settings_panel.visible)
	settings_open = false
	if settings_panel != null:
		settings_panel.visible = false
	_cancel_settings_armed()
	if was_open and world != null:
		world.input_locked = blocks_world_input()

func _refresh_settings_armed() -> void:
	## Confirmation dédiée sous « GESTION DE LA PARTIE » (ANNULER / EFFACER ET RECOMMENCER) ;
	## le bouton RÉINITIALISER de la ligne garde son libellé et n'efface jamais au second clic.
	if settings_confirm_slot != null:
		settings_confirm_slot.visible = settings_armed
	if settings_confirm_panel != null:
		settings_confirm_panel.visible = settings_armed

func _cancel_settings_armed() -> void:
	if not settings_armed:
		return
	settings_armed = false
	_refresh_settings_armed()
	# Rend le focus clavier/manette à RÉINITIALISER quand la confirmation se referme (croix ANNULER ou Échap).
	if settings_open and settings_panel != null and settings_panel.visible and settings_reset_button != null and settings_reset_button.is_inside_tree():
		settings_reset_button.grab_focus()

func _on_settings_save_pressed() -> void:
	if game != null:
		game.manual_save()

func _on_settings_help_pressed() -> void:
	## Ligne AIDE du panneau GESTION DE LA PARTIE : referme le panneau et ouvre l'aide.
	_open_help_popup()

func _on_settings_reset_pressed() -> void:
	## Affiche la confirmation ; un second clic sur la ligne ne réinitialise jamais directement.
	if settings_armed:
		return
	settings_armed = true
	_refresh_settings_armed()
	if settings_reset_cancel_button != null and is_inside_tree():
		settings_reset_cancel_button.grab_focus()

func _confirm_settings_reset() -> void:
	if not settings_armed or game == null:
		return
	settings_armed = false
	_refresh_settings_armed()
	game.new_game()

# ───────────────────────────── Page de niveau (rond d'expérience) ─────────────────────────────

func _build_level_page() -> void:
	## Petite page du rond d'expérience : niveau courant, XP dans le niveau et bonus.
	level_page = PanelContainer.new()
	level_page.name = "LevelPage"
	level_page.add_theme_stylebox_override("panel", _sb(C_PET_ROOM_BG, C_PET_BLUE, 3, 18, 8.0, true))
	level_page.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(level_page)
	_place(level_page, Control.PRESET_TOP_WIDE, 12, 142, -12, 142)
	level_page.visible = false
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 8)
	level_page.add_child(vb)
	var header_panel := PanelContainer.new()
	header_panel.name = "LevelPageHeader"
	header_panel.add_theme_stylebox_override("panel", _sb(C_PET_BLUE_DARK, C_PET_BLUE, 2, 12, 6.0, false))
	vb.add_child(header_panel)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 7)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_panel.add_child(header)
	header.add_child(HudGlyph.new("level", C_PET_GOLD, 20.0))
	var title := _mk_label("NIVEAU", 17, C_PET_TEXT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(title)
	level_page_close_button = _mk_close_button("LevelPageCloseButton", "Fermer la page de niveau", _close_level_page)
	header.add_child(level_page_close_button)
	var body := VBoxContainer.new()
	body.name = "LevelPageBody"
	body.add_theme_constant_override("separation", 10)
	vb.add_child(body)
	xp_page_ring = XpRingBadge.new(216.0)
	xp_page_ring.name = "LevelPageRing"
	xp_page_ring.set_interactive(false)
	xp_page_ring.set_rich(true)
	xp_page_ring.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(xp_page_ring)
	var info := VBoxContainer.new()
	info.name = "LevelPageInfo"
	info.add_theme_constant_override("separation", 7)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(info)
	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 8)
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(top_row)
	level_page_level_label = _mk_label("Niveau 1 sur 8", 17, C_PET_TEXT)
	level_page_level_label.name = "LevelPageLevelLabel"
	level_page_level_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	level_page_level_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_row.add_child(level_page_level_label)
	level_page_total_label = _mk_label("XP totale : 0 / 700", 12, C_PET_BLUE_SOFT)
	level_page_total_label.name = "LevelPageTotalLabel"
	level_page_total_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top_row.add_child(level_page_total_label)
	level_page_bar = _mk_bar(C_CYAN, 10.0)
	level_page_bar.name = "LevelPageXpBar"
	level_page_bar.min_value = 0.0
	level_page_bar.max_value = 1.0
	level_page_bar.step = 0.0
	level_page_bar.value = 0.0
	info.add_child(level_page_bar)
	var xp_row := HBoxContainer.new()
	xp_row.add_theme_constant_override("separation", 8)
	xp_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(xp_row)
	level_page_xp_label = _mk_label("0 / 100 XP dans ce niveau", 13, C_PET_TEXT)
	level_page_xp_label.name = "LevelPageXpLabel"
	level_page_xp_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	level_page_xp_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	xp_row.add_child(level_page_xp_label)
	level_page_next_label = _mk_label("100 XP avant le niveau 2", 12, C_PET_GOLD)
	level_page_next_label.name = "LevelPageNextLabel"
	level_page_next_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	xp_row.add_child(level_page_next_label)
	var bonus_card := PanelContainer.new()
	bonus_card.name = "LevelPageBonusCard"
	bonus_card.add_theme_stylebox_override("panel", _sb(C_PANEL_2, C_BORDER, 1, 10, 7.0, false))
	bonus_card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.add_child(bonus_card)
	var bonus_row := HBoxContainer.new()
	bonus_row.add_theme_constant_override("separation", 7)
	bonus_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bonus_card.add_child(bonus_row)
	bonus_row.add_child(HudGlyph.new("level", C_PET_GOLD, 16.0))
	level_page_bonus_label = _mk_label("Bonus permanent : +0 % de vitesse de réparation", 13, C_PET_GOLD)
	level_page_bonus_label.name = "LevelPageBonusLabel"
	level_page_bonus_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	level_page_bonus_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bonus_row.add_child(level_page_bonus_label)

func _refresh_level_page() -> void:
	if game == null or level_page == null:
		return
	var maxed: bool = game.player_level_is_maxed()
	var progress := clampf(float(game.xp_progress_in_level()) / float(TycoonGame.XP_PER_LEVEL), 0.0, 1.0)
	var bonus_pct := int(round(game.player_level_speed_bonus() * 100.0))
	if xp_page_ring != null:
		xp_page_ring.set_state(game.level, progress, maxed)
	if level_page_level_label != null:
		level_page_level_label.text = ("Niveau maximum %d sur %d" % [game.level, TycoonGame.PLAYER_LEVEL_MAX]) if maxed else ("Niveau %d sur %d" % [game.level, TycoonGame.PLAYER_LEVEL_MAX])
	if level_page_total_label != null:
		level_page_total_label.text = "XP totale : %d / %d" % [mini(game.xp, TycoonGame.XP_FOR_MAX_LEVEL), TycoonGame.XP_FOR_MAX_LEVEL]
	if level_page_xp_label != null:
		level_page_xp_label.text = "%d / %d XP dans ce niveau" % [game.xp_progress_in_level(), TycoonGame.XP_PER_LEVEL]
	if level_page_next_label != null:
		level_page_next_label.text = "Niveau maximum atteint" if maxed else ("%d XP avant le niveau %d" % [game.xp_remaining_in_level(), game.level + 1])
	if level_page_bonus_label != null:
		level_page_bonus_label.text = "Bonus permanent : +%d %% de vitesse de réparation" % bonus_pct
	if level_page_bar != null:
		level_page_bar.value = progress
		level_page_bar.add_theme_stylebox_override("fill", _sb(C_GOLD if maxed else C_CYAN, Color(0, 0, 0, 0), 0, 5, 0.0, false))

func _toggle_level_page() -> void:
	if level_page_open:
		_close_level_page()
	else:
		_open_level_page()

func _open_level_page() -> void:
	## Ouvre la petite page de niveau depuis le rond d'expérience ; referme les autres panneaux.
	if level_page == null or is_modal_open():
		return
	_hide_level_tip()
	hide_tutorial_pointer()
	_close_help_popup()
	_close_settings_panel()
	if menu_open or (menu_panel != null and menu_panel.visible):
		_set_menu_open(false)
	if current_room_id != "" or (room_panel != null and room_panel.visible):
		_close_room_panel()
	_close_stats_panel()
	level_page_open = true
	level_page.visible = true
	_refresh_level_page()
	if world != null:
		world.input_locked = blocks_world_input()
	if level_page_close_button != null and is_inside_tree():
		level_page_close_button.grab_focus()

func _close_level_page() -> void:
	var was_open: bool = level_page_open or (level_page != null and level_page.visible)
	level_page_open = false
	if level_page != null:
		level_page.visible = false
	if was_open and xp_ring != null and xp_ring.is_inside_tree():
		xp_ring.grab_focus()
	if was_open and world != null:
		world.input_locked = blocks_world_input()

func _open_menu_tab(tab: String) -> void:
	## Ouvre le menu AMÉLIORATIONS sur un onglet (panneau argent de la barre du haut).
	if game == null or menu_panel == null:
		return
	hide_tutorial_pointer()
	_close_help_popup()
	var wanted := tab if tab_buttons.has(tab) else "shop"
	active_tab = wanted
	if menu_open and menu_panel.visible:
		_clear_armed()
		_refresh_tab_styles()
		_rebuild_menu_rows(false)
		if tab_buttons.has(active_tab):
			(tab_buttons[active_tab] as Button).grab_focus()
	else:
		_set_menu_open(true)
	_refresh_bottom_nav()

# ───────────────────────────── Statistiques (barre du bas) ─────────────────────────────

## Chaque tuile associe un libellé et une icône à la valeur de la simulation.
const STATS_TILES := [
	["money", "ARGENT", "coin", C_MINT],
	["rep", "RÉPUTATION", "star", C_GOLD],
	["level", "NIVEAU", "level", C_GOLD],
	["xp", "XP TOTALE", "bolt", C_CYAN_SOFT],
	["clients", "CLIENTS SERVIS", "people", C_CYAN_SOFT],
	["repairs", "RÉPARATIONS", "tab_tools", C_ORANGE],
	["contracts_done", "CONTRATS TERMINÉS", "check", C_MINT],
	["contracts_active", "CONTRATS EN COURS", "clock", C_ORANGE],
	["staff", "EMPLOYÉS", "tab_employees", C_MINT],
	["benches", "ÉTABLIS", "tab_workbenches", C_PET_GOLD],
	["rooms", "PIÈCES DÉBLOQUÉES", "room_reception", C_CYAN_SOFT],
	["satisfaction", "SATISFACTION", "star", C_MINT],
]

func _build_stats_panel() -> void:
	## Panneau STATISTIQUES (bouton « Statistiques » de la barre basse) : chiffres clés de la partie.
	stats_panel = PanelContainer.new()
	stats_panel.name = "StatsPanel"
	stats_panel.add_theme_stylebox_override("panel", _sb(C_MGMT_BG, C_MGMT_BORDER, 2, 16, 16.0, true))
	stats_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(stats_panel)
	_place(stats_panel, Control.PRESET_TOP_WIDE, 12, 142, -12, 142)
	stats_panel.visible = false
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	stats_panel.add_child(vb)
	var header := HBoxContainer.new()
	header.name = "StatsHeader"
	header.add_theme_constant_override("separation", 8)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(header)
	header.add_child(NavIcon.new("nav_stats", 22.0))
	var title := _mk_bold_label("STATISTIQUES", 16, C_MGMT_TEXT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(title)
	header.add_child(_mk_close_button("StatsCloseButton", "Fermer les statistiques", _close_stats_panel))
	vb.add_child(_mgmt_separator(9.0, 9.0))
	stats_grid = GridContainer.new()
	stats_grid.name = "StatsGrid"
	stats_grid.columns = 2
	stats_grid.add_theme_constant_override("h_separation", 8)
	stats_grid.add_theme_constant_override("v_separation", 8)
	vb.add_child(stats_grid)
	for raw_tile in STATS_TILES:
		var key := str(raw_tile[0])
		var tile := PanelContainer.new()
		tile.name = "Stat_" + key
		var tsb := _sb(Color(0.080, 0.170, 0.318, 0.92), C_MGMT_LINE, 1, 10, 0.0, false)
		tsb.content_margin_left = 10.0
		tsb.content_margin_right = 10.0
		tsb.content_margin_top = 6.0
		tsb.content_margin_bottom = 7.0
		tile.add_theme_stylebox_override("panel", tsb)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stats_grid.add_child(tile)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 13)
		tile.add_child(row)
		row.add_child(HudGlyph.new(str(raw_tile[2]), raw_tile[3], 31.0))
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 1)
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(tv)
		tv.add_child(_mk_label(str(raw_tile[1]), 13, C_MGMT_SUB))
		var val := _mk_bold_label("—", 19, C_MGMT_TEXT)
		val.name = "StatValue"
		tv.add_child(val)
		stats_value_labels[key] = val

func _set_stat_value(key: String, text: String) -> void:
	if stats_value_labels.has(key):
		(stats_value_labels[key] as Label).text = text

func _refresh_stats_panel() -> void:
	## Recalcule les chiffres clés affichés (lecture seule, aucune économie calculée ici).
	if stats_value_labels.is_empty() or game == null:
		return
	_set_stat_value("money", game.fmt_money(game.money))
	_set_stat_value("rep", game.fmt_rep(game.reputation))
	_set_stat_value("level", "%d / %d" % [game.level, TycoonGame.PLAYER_LEVEL_MAX])
	_set_stat_value("xp", "%d / %d" % [mini(game.xp, TycoonGame.XP_FOR_MAX_LEVEL), TycoonGame.XP_FOR_MAX_LEVEL])
	_set_stat_value("clients", str(game.clients_served))
	_set_stat_value("repairs", str(game.repairs_completed))
	_set_stat_value("contracts_done", "%d / %d" % [game.contracts_completed.size(), game.c.contracts.size()])
	_set_stat_value("contracts_active", str(game.contracts_active.size()))
	_set_stat_value("staff", str(game.employees.size()))
	_set_stat_value("benches", "%d / %d" % [game.bench_levels.size(), game.c.bench_slots.size()])
	_set_stat_value("rooms", "%d / %d" % [game.unlocked_rooms.size(), (game.c.get("rooms", []) as Array).size()])
	_set_stat_value("satisfaction", "%d %%" % int(round(game.satisfaction_ratio() * 100.0)))

func _toggle_stats_panel() -> void:
	if stats_open:
		_close_stats_panel()
	else:
		_open_stats_panel()

func _open_stats_panel() -> void:
	## Ouvre le panneau STATISTIQUES (bouton de la barre basse) ; referme les autres panneaux.
	if stats_panel == null or is_modal_open():
		return
	_hide_level_tip()
	hide_tutorial_pointer()
	_close_help_popup()
	_close_settings_panel()
	_close_level_page()
	if menu_open or (menu_panel != null and menu_panel.visible):
		_set_menu_open(false)
	if current_room_id != "" or (room_panel != null and room_panel.visible):
		_close_room_panel()
	stats_open = true
	stats_panel.visible = true
	_refresh_stats_panel()
	if world != null:
		world.input_locked = blocks_world_input()
	_refresh_bottom_nav()

func _close_stats_panel() -> void:
	var was_open: bool = stats_open or (stats_panel != null and stats_panel.visible)
	stats_open = false
	if stats_panel != null:
		stats_panel.visible = false
	if was_open:
		if world != null:
			world.input_locked = blocks_world_input()
		_refresh_bottom_nav()

# ───────────────────────────── Toasts ─────────────────────────────

const TOAST_MAX_VISIBLE := 3
const TOAST_MAX_WIDTH := 696.0
const TOAST_MIN_WIDTH := 280.0
const TOAST_SIDE_MARGIN := 12.0
## Sous la barre supérieure et le ruban du badge de niveau.
const TOAST_TOP_GAP := 116.0
const TOAST_MAX_HEIGHT := 300.0

func _build_toasts() -> void:
	toast_box = VBoxContainer.new()
	toast_box.name = "Toasts"
	toast_box.add_theme_constant_override("separation", 8)
	toast_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	toast_box.alignment = BoxContainer.ALIGNMENT_BEGIN
	toast_box.z_index = 100
	root.add_child(toast_box)
	# Ancré en haut au centre : les notifications ne recouvrent ni la barre supérieure,
	# ni les boutons du bas, ni la fiche de pièce (la hauteur est bornée au-dessus d'elle).
	toast_box.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_layout_toasts()
	if not root.resized.is_connected(_layout_toasts):
		root.resized.connect(_layout_toasts)
	if room_panel != null:
		if not room_panel.visibility_changed.is_connected(_layout_toasts):
			room_panel.visibility_changed.connect(_layout_toasts)
		if not room_panel.resized.is_connected(_layout_toasts):
			room_panel.resized.connect(_layout_toasts)
	_layout_toasts.call_deferred()

func _toast_layout_size() -> Vector2:
	# Taille de la racine du HUD (zone sûre retirée sur mobile) : les notifications y sont ancrées.
	if root != null and root.size.x > 1.0 and root.size.y > 1.0:
		return root.size
	if is_inside_tree():
		var vp := get_viewport()
		if vp != null:
			var vis := vp.get_visible_rect().size
			if vis.x > 1.0 and vis.y > 1.0:
				return vis - Vector2(safe_insets.x + safe_insets.z, safe_insets.y + safe_insets.w)
	return Vector2(720.0, 1280.0)

func _layout_toasts() -> void:
	if toast_box == null:
		return
	var vp := _toast_layout_size()
	var width := clampf(vp.x - TOAST_SIDE_MARGIN * 2.0, TOAST_MIN_WIDTH, TOAST_MAX_WIDTH)
	var top := TOAST_TOP_GAP
	var bottom_limit := vp.y - 16.0
	if room_panel != null and room_panel.visible:
		var panel_top := vp.y + room_panel.offset_top
		if panel_top > top + 88.0:
			bottom_limit = minf(bottom_limit, panel_top - 10.0)
	var height := clampf(bottom_limit - top, 88.0, TOAST_MAX_HEIGHT)
	toast_box.position = Vector2((vp.x - width) * 0.5, top)
	toast_box.size = Vector2(width, height)

func _toast_kind(kind: String) -> Array:
	## [liseré, pastille, glyphe, en-tête] d'une catégorie de notification (voir TOAST_KINDS).
	return TOAST_KINDS.get(kind, TOAST_KINDS["info"])

func _bb_escape(text: String) -> String:
	return text.replace("[", "[lb]")

func _on_toast(text: String, kind: String = "info") -> void:
	if game != null and text == game._pending_offline_text and not game.last_offline_summary.is_empty():
		# La fenêtre de retour détaille déjà ces revenus.
		return
	## Notification simple : pastille de sa catégorie (ATTENTION, SUCCÈS, RÉCOMPENSE, INFORMATION).
	var k := _toast_kind(kind)
	_on_toast_card(str(k[3]), text, "", kind)

func _on_toast_card(title: String, text: String, tag: String = "", kind: String = "info") -> void:
	## Pastille de notification : capsule bleu nuit à liseré coloré, pastille ronde au symbole de
	## sa catégorie (« ! » orange pour une alerte, « i », coche, cadeau), message et valeur entre
	## parenthèses (corail si négative ou néfaste), chevron ; une ligne (deux si le message est
	## long), 3 pastilles visibles au plus, effacement automatique. Le titre reste une métadonnée.
	if toast_box == null or text == "":
		return
	_layout_toasts()
	var k := _toast_kind(kind)
	var border_col: Color = k[0]
	var badge_col: Color = k[1]
	var tag_col := C_TOAST_TEXT
	if tag != "":
		if tag.begins_with("−") or tag.begins_with("-") or (kind == "warning" and not tag.begins_with("+")):
			tag_col = C_TOAST_NEG
		else:
			tag_col = border_col.lightened(0.38)
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	panel.set_meta("toast_title", title)
	panel.set_meta("toast_text", text)
	panel.set_meta("toast_tag", tag)
	panel.set_meta("toast_tag_color", tag_col)
	panel.set_meta("toast_kind", kind)
	var sb := _sb(C_TOAST_BG, border_col, 3, 22, 0.0, true)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.32)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 3)
	sb.content_margin_left = 6.0
	sb.content_margin_right = 12.0
	sb.content_margin_top = 2.0
	sb.content_margin_bottom = 2.0
	panel.add_theme_stylebox_override("panel", sb)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 10)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(hb)
	hb.add_child(ToastBadge.new(str(k[2]), badge_col, 36.0))
	var font := _bold_font()
	var msg_w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	var tag_w := 0.0
	if tag != "":
		tag_w = font.get_string_size(" (%s)." % tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 17).x
	var text_w := clampf(msg_w + tag_w + 8.0, 40.0, 548.0)
	var bb := "[color=#%s]%s[/color]" % [C_TOAST_TEXT.to_html(false), _bb_escape(text)]
	if tag != "":
		bb += " [color=#%s](%s).[/color]" % [tag_col.to_html(false), _bb_escape(tag)]
	var rtl := RichTextLabel.new()
	rtl.name = "ToastText"
	rtl.bbcode_enabled = true
	rtl.fit_content = true
	rtl.scroll_active = false
	rtl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rtl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rtl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rtl.add_theme_font_override("normal_font", font)
	rtl.add_theme_font_size_override("normal_font_size", 17)
	rtl.add_theme_constant_override("line_separation", 1)
	rtl.custom_minimum_size = Vector2(text_w, 0.0)
	rtl.text = bb
	hb.add_child(rtl)
	hb.add_child(HudGlyph.new("chevron_right", C_TOAST_CHEVRON, 16.0))
	toast_box.add_child(panel)
	while toast_box.get_child_count() > TOAST_MAX_VISIBLE:
		var oldest := toast_box.get_child(0)
		toast_box.remove_child(oldest)
		var old_tw: Variant = oldest.get_meta("toast_tween", null)
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
		oldest.queue_free()
	panel.modulate.a = 0.0
	var tw := panel.create_tween()
	tw.tween_property(panel, "modulate:a", 1.0, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_interval(3.4)
	tw.tween_property(panel, "modulate:a", 0.0, 0.30).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	tw.tween_callback(panel.queue_free)
	panel.set_meta("toast_tween", tw)

func _close_menu() -> void:
	_set_menu_open(false)

func _set_menu_open(open: bool) -> void:
	if menu_panel == null:
		return
	menu_open = open
	if open:
		_hide_level_tip()
		hide_tutorial_pointer()
		_close_help_popup()
		_close_settings_panel()
		_close_level_page()
		_close_stats_panel()
		_close_daily_popup()
	menu_panel.visible = open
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
	_refresh_bottom_nav()

func _on_home_pressed() -> void:
	_close_help_popup()
	_close_settings_panel()
	_close_level_page()
	_close_stats_panel()
	_close_room_panel()
	if menu_open:
		_set_menu_open(false)
	if world != null:
		world.reset_camera()

func open_room(room_id: String, staff_first: bool = false) -> void:
	if game == null or game.room_def(room_id).is_empty():
		return
	_hide_level_tip()
	hide_tutorial_pointer()
	_close_help_popup()
	_close_settings_panel()
	_close_level_page()
	_close_stats_panel()
	if menu_open:
		_set_menu_open(false)
	_clear_armed()
	current_room_id = room_id
	_show_staff = staff_first
	_room_armed = ""
	_room_selected_item = ""
	_refresh_room_panel()
	if room_panel != null:
		room_panel.visible = true
	if world != null:
		if world._is_portrait_layout():
			var panel_h := 520.0 + safe_insets.w
			if room_panel != null:
				panel_h = maxf(0.0, -room_panel.offset_top + safe_insets.w)
			world.set_panel_inset(0.0, panel_h)
		else:
			world.set_panel_inset(190.0, 0.0)
		world.focus_room(room_id)
	_refresh_bottom_nav()

func _unhandled_input(event: InputEvent) -> void:
	## Un clic gauche qui n'a pas été pris par un panneau (menu, fiche pièce, aide,
	## paramètres, page de niveau) ferme le panneau ouvert. Le clic droit, la molette
	## et les mouvements restent disponibles pour la caméra.
	if event is InputEventMouseButton and not is_modal_open():
		var mb_click := event as InputEventMouseButton
		if mb_click.pressed and mb_click.button_index == MOUSE_BUTTON_LEFT:
			if help_popup != null and help_popup.visible:
				_close_help_popup()
				get_viewport().set_input_as_handled()
				return
			if settings_open:
				_close_settings_panel()
				get_viewport().set_input_as_handled()
				return
			if level_page_open:
				_close_level_page()
				get_viewport().set_input_as_handled()
				return
			if stats_open:
				_close_stats_panel()
				get_viewport().set_input_as_handled()
				return
			if menu_open:
				_set_menu_open(false)
				get_viewport().set_input_as_handled()
				return
			if room_panel != null and room_panel.visible:
				_close_room_panel()
				get_viewport().set_input_as_handled()
				return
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
				_close_help_popup()
				get_viewport().set_input_as_handled()
			elif settings_open:
				if settings_armed:
					_cancel_settings_armed()
				else:
					_close_settings_panel()
				get_viewport().set_input_as_handled()
			elif level_page_open:
				_close_level_page()
				get_viewport().set_input_as_handled()
			elif stats_open:
				_close_stats_panel()
				get_viewport().set_input_as_handled()
			elif menu_open:
				if confirm_key != "":
					_cancel_armed()
				else:
					_set_menu_open(false)
				get_viewport().set_input_as_handled()
			elif room_panel != null and room_panel.visible:
				if _room_armed != "":
					_room_armed = ""
					_refresh_room_panel(true)
				elif confirm_key != "":
					_cancel_armed()
				else:
					_close_room_panel()
				get_viewport().set_input_as_handled()

# ───────────────────────────── Rafraîchissements ─────────────────────────────

var _income_flash := 0.0

func _pulse_income() -> void:
	_income_flash = 0.55
	money_label.add_theme_color_override("font_color", C_BAR_INCOME)

func _process(delta: float) -> void:
	if _income_flash > 0.0:
		_income_flash -= delta
		if _income_flash <= 0.0:
			money_label.add_theme_color_override("font_color", C_WHITE)
	if game == null:
		return
	if world != null and room_panel.visible:
		_update_module_marker()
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
		if room_panel.visible:
			_update_room_activity()
		_refresh_daily_button()
		if menu_open and active_tab == "contracts":
			_refresh_contract_timers()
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
	hide_tutorial_pointer()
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
	_nav_state_key = ""
	_clock_minute = -1
	_clients_tip_sig = ""
	_close_room_panel()
	_close_help_popup()
	_close_settings_panel()
	_close_level_page()
	_close_stats_panel()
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
	if stats_panel != null and stats_panel.visible:
		_refresh_stats_panel()
	if room_panel != null and room_panel.visible:
		if _room_panel_signature() != _room_panel_sig:
			# Garder le défilement pendant une mise à jour de la fiche déjà ouverte.
			_refresh_room_panel(true)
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
	if date_label != null:
		var d := Time.get_date_dict_from_system()
		var wd := clampi(int(d.get("weekday", 0)), 0, 6)
		var mo := clampi(int(d.get("month", 1)), 1, 12)
		date_label.text = "%s %d %s" % [WEEKDAYS_FR[wd], int(d.get("day", 1)), MONTHS_FR[mo]]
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

func _refresh_top_bar() -> void:
	## Barre supérieure : badge de niveau, argent + revenu du jour, réputation (étoile)
	## et nombre de clients (personnes), horloge + date du jour, engrenage (gestion de la partie).
	if game == null or money_label == null:
		return
	var money_txt := game.fmt_money(game.money)
	var money_digits := money_txt.trim_suffix(" €")
	money_label.text = money_digits
	money_label.add_theme_font_size_override("font_size", 30 if money_digits.length() <= 6 else (26 if money_digits.length() <= 8 else 22))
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
	_refresh_clients()
	level_label.text = str(game.level)
	var level_bonus_pct := int(round(game.player_level_speed_bonus() * 100.0))
	if game.player_level_is_maxed():
		level_label.tooltip_text = "Niveau maximum %d — bonus permanent +%d %% vitesse de réparation (%d XP au total)" % [game.level, level_bonus_pct, game.xp]
	else:
		level_label.tooltip_text = "Niveau %d — bonus permanent +%d %% vitesse de réparation — %d / %d XP (%d XP avant le niveau %d)" % [game.level, level_bonus_pct, game.xp_progress_in_level(), TycoonGame.XP_PER_LEVEL, game.xp_remaining_in_level(), game.level + 1]
	if xp_ring != null:
		var lvl_maxed: bool = game.player_level_is_maxed()
		var lvl_progress := 1.0 if lvl_maxed else clampf(float(game.xp_progress_in_level()) / float(TycoonGame.XP_PER_LEVEL), 0.0, 1.0)
		xp_ring.set_state(game.level, lvl_progress, lvl_maxed)
		if lvl_maxed:
			xp_ring.tooltip_text = "Niveau maximum %d — expérience complète. Touchez pour voir la progression." % game.level
		else:
			xp_ring.tooltip_text = "Niveau %d — %d / %d XP dans ce niveau. Touchez pour voir la progression." % [game.level, game.xp_progress_in_level(), TycoonGame.XP_PER_LEVEL]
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
	if level_page_open:
		_refresh_level_page()
	_refresh_bottom_nav()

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
	if game == null or money_panel == null or game.shop_level_index > 0 or game.clients_served > 0:
		return
	if menu_open or settings_open or level_page_open or is_modal_open() or (room_panel != null and room_panel.visible):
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
