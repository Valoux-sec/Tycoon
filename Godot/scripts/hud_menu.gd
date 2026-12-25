extends "res://scripts/hud_rooms.gd"
## Menu à 5 onglets du HUD : panneau, onglets, lignes, cartes employés (menu ou personnel
## de la fiche pièce), confirmation en deux temps et navigation clavier. S'appuie sur les
## styles et l'état de hud_style.gd.

var _contract_timer_labels := {}

func _build_menu() -> void:
	menu_panel = PanelContainer.new()
	menu_panel.name = "MenuPanel"
	menu_panel.add_theme_stylebox_override("panel", _sb(C_PET_ROOM_BG, C_MGMT_BORDER, 1, 18, 12.0, true))
	menu_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(menu_panel)
	_place(menu_panel, Control.PRESET_FULL_RECT, 12, MENU_TOP_OFFSET, -12, NAV_TOP_OFFSET)
	menu_panel.visible = false
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	menu_panel.add_child(vb)
	# Bandeau et solde disponible.
	var header_panel := PanelContainer.new()
	header_panel.name = "MenuHeader"
	header_panel.add_theme_stylebox_override("panel", _sb(C_PET_ROOM_BG, C_MGMT_BORDER, 0, 10, 2.0))
	vb.add_child(header_panel)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 7)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_panel.add_child(header)
	var title := _mk_bold_label("Améliorations", 20, C_PET_TEXT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(title)
	header.add_child(_mk_close_button("MenuCloseButton", "Fermer le menu", _close_menu))
	var tabs_grid := GridContainer.new()
	tabs_grid.name = "TabsGrid"
	tabs_grid.columns = TABS.size()
	tabs_grid.add_theme_constant_override("h_separation", 4)
	tabs_grid.add_theme_constant_override("v_separation", 3)
	vb.add_child(tabs_grid)
	for i in TABS.size():
		var tab_def: Array = TABS[i]
		var btn := Button.new()
		btn.text = str(tab_def[1])
		btn.custom_minimum_size = Vector2(0, 42)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_switch_tab.bind(str(tab_def[0])))
		tabs_grid.add_child(btn)
		tab_buttons[str(tab_def[0])] = btn
	_refresh_tab_styles()
	menu_scroll = ScrollContainer.new()
	menu_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	menu_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(menu_scroll)
	rows_box = VBoxContainer.new()
	rows_box.add_theme_constant_override("separation", 7)
	rows_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_scroll.add_child(rows_box)
	rows_box.minimum_size_changed.connect(_fit_menu_to_content, CONNECT_DEFERRED)
	menu_panel.minimum_size_changed.connect(_fit_menu_to_content, CONNECT_DEFERRED)
	root.resized.connect(_fit_menu_to_content, CONNECT_DEFERRED)
	# Barre de confirmation en deux temps (VERT = confirmer, ROUGE = action dangereuse).
	confirm_panel = PanelContainer.new()
	confirm_panel.name = "ConfirmPanel"
	confirm_panel.add_theme_stylebox_override("panel", _sb(C_PET_CARD, C_PET_BLUE, 2, 12, 8.0, true))
	confirm_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	confirm_panel.visible = false
	vb.add_child(confirm_panel)
	var chb := HBoxContainer.new()
	chb.add_theme_constant_override("separation", 8)
	confirm_panel.add_child(chb)
	var ctv := VBoxContainer.new()
	ctv.add_theme_constant_override("separation", 1)
	ctv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctv.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	ctv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	chb.add_child(ctv)
	confirm_title = _mk_label("Confirmer", 13, C_PET_TEXT)
	confirm_title.clip_text = true
	confirm_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	ctv.add_child(confirm_title)
	confirm_price = _mk_label("", 12, C_PET_GOLD)
	ctv.add_child(confirm_price)
	var cancel_btn := Button.new()
	cancel_btn.text = "ANNULER"
	cancel_btn.custom_minimum_size = Vector2(96, 36)
	cancel_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	cancel_btn.tooltip_text = "Annuler l'action sélectionnée"
	cancel_btn.pressed.connect(_cancel_armed)
	_style_button(cancel_btn, C_PET_NAVY, C_PET_TEXT, C_PET_BLUE_SOFT, 12, 10, 8)
	chb.add_child(cancel_btn)
	confirm_ok = Button.new()
	confirm_ok.text = "CONFIRMER"
	confirm_ok.custom_minimum_size = Vector2(112, 36)
	confirm_ok.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	confirm_ok.tooltip_text = "Confirmer l'action sélectionnée"
	confirm_ok.pressed.connect(_confirm_armed)
	_style_button(confirm_ok, C_PET_GREEN, _pet_button_fg("green"), Color(0.66, 0.95, 0.62), 12, 8, 7)
	_style_pet_button(confirm_ok, "green", 8.0, 7.0)
	chb.add_child(confirm_ok)

func _fit_menu_to_content() -> void:
	if not menu_open or not menu_panel.visible:
		return
	# Conserver les onglets et la confirmation visibles, seules les lignes défilent.
	var fixed_height := menu_panel.get_combined_minimum_size().y - menu_scroll.get_combined_minimum_size().y
	var height := ceilf(fixed_height + rows_box.get_combined_minimum_size().y)
	menu_panel.offset_top = maxf(MENU_TOP_OFFSET, root.size.y + NAV_TOP_OFFSET - height)

func _refresh_contract_timers() -> void:
	# La simulation ne signale que les événements. Le compte à rebours continue entre eux.
	for cid in _contract_timer_labels:
		if game.contracts_active.has(cid):
			var label: Label = _contract_timer_labels[cid]
			label.text = GameMenus.active_contract_text(game, game.contract_by_id(cid), game.contracts_active[cid])

func _refresh_tab_styles() -> void:
	for tab in tab_buttons.keys():
		var b: Button = tab_buttons[tab]
		var on: bool = tab == active_tab
		_style_button(b, C_PET_TAB_SELECTED if on else C_PET_CARD, C_PET_DARK if on else C_PET_TEXT, Color.TRANSPARENT, 13, 4, 5)
		b.add_theme_font_override("font", _bold_font())

func _switch_tab(tab: String) -> void:
	if not tab_buttons.has(tab):
		return
	active_tab = tab
	_clear_armed()
	_refresh_tab_styles()
	if menu_open:
		(tab_buttons[active_tab] as Button).grab_focus()
	_rebuild_menu_rows(false)
	_refresh_bottom_nav()

func _rebuild_menu_rows(keep_scroll: bool = true) -> void:
	if rows_box == null or game == null:
		return
	var sv := menu_scroll.scroll_vertical if (keep_scroll and menu_scroll != null) else 0
	var focus_row := _focused_row_name()
	_contract_timer_labels.clear()
	_clear_children(rows_box)
	for row in game.get_menu_rows(active_tab):
		if typeof(row) != TYPE_DICTIONARY:
			continue
		_build_row(row)
	if keep_scroll and menu_scroll != null:
		menu_scroll.set_deferred("scroll_vertical", sv)
	elif menu_scroll != null:
		menu_scroll.scroll_vertical = 0
		menu_scroll.set_deferred("scroll_vertical", 0)
	# Conserve le focus clavier sur la même ligne ou le même bouton de repli après reconstruction.
	if focus_row != "":
		var focus_node: Node = rows_box.get_node_or_null(focus_row)
		if focus_node == null:
			focus_node = rows_box.find_child(focus_row, true, false)
		var focus_btn := _first_button_in(focus_node)
		if focus_btn != null and not focus_btn.disabled:
			focus_btn.grab_focus()
	_menu_dirty = false
	_fit_menu_to_content.call_deferred()

func _focused_row_name() -> String:
	if not is_inside_tree():
		return ""
	var n: Node = get_viewport().gui_get_focus_owner()
	while n != null and n != rows_box:
		if n is Control and str(n.name).begins_with("Row_"):
			return str(n.name)
		n = n.get_parent()
	return ""

func _first_button_in(node: Node) -> Button:
	if node == null:
		return null
	if node is Button:
		return node as Button
	for ch in node.get_children():
		var b := _first_button_in(ch)
		if b != null:
			return b
	return null

func _rows_target() -> VBoxContainer:
	## Conteneur des lignes en cours de construction : le menu, ou le bloc personnel d'une pièce.
	return _row_target if _row_target != null else rows_box

func _build_rows_into(target: VBoxContainer, rows: Array, staff_cards: bool, in_room: bool) -> void:
	## Construit une liste de lignes (menu ou personnel d'une fiche pièce) dans `target`.
	## `in_room` : la confirmation en deux temps reconstruit la fiche pièce, pas le menu.
	var prev_target := _row_target
	var prev_staff := _staff_cards_active
	var prev_room := _row_in_room
	_row_target = target
	_staff_cards_active = staff_cards
	_row_in_room = in_room
	for row in rows:
		if typeof(row) == TYPE_DICTIONARY:
			_build_row(row)
	_row_target = prev_target
	_staff_cards_active = prev_staff
	_row_in_room = prev_room

func _build_row(row: Dictionary) -> void:
	var kind := str(row.get("type", ""))
	var target := _rows_target()
	if kind == "section":
		if _staff_cards_active:
			var band := PanelContainer.new()
			band.add_theme_stylebox_override("panel", _sb(C_PET_ROOM_BG, C_PET_BLUE, 0, 10, 5.0))
			band.mouse_filter = Control.MOUSE_FILTER_IGNORE
			target.add_child(band)
			var bhb := HBoxContainer.new()
			bhb.add_theme_constant_override("separation", 6)
			bhb.mouse_filter = Control.MOUSE_FILTER_IGNORE
			band.add_child(bhb)
			bhb.add_child(HudGlyph.new("tab_employees", C_PET_GOLD, 16.0))
			var bl := _mk_bold_label(str(row.get("title", "")), 13, C_PET_TEXT)
			bl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			bhb.add_child(bl)
			return
		var sec := _mk_bold_label(str(row.get("title", "")), 14, C_GOLD)
		sec.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		target.add_child(sec)
		return
	if kind == "info":
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", _sb(C_PET_ROOM_BG, C_MGMT_BORDER, 0, 10, 7.0, false))
		p.mouse_filter = Control.MOUSE_FILTER_STOP
		target.add_child(p)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 1)
		p.add_child(vb)
		vb.add_child(_mk_bold_label(str(row.get("title", "")), 16, C_PET_TEXT, true))
		vb.add_child(_mk_label(str(row.get("subtitle", "")), 14, C_PET_SUBTEXT, true))
		return
	if kind != "row":
		return
	if _is_employee_card_key(str(row.get("key", ""))):
		_build_employee_card(row)
		return
	var state := str(row.get("state", "action"))
	if state == "locked":
		_build_locked_row(row)
	else:
		_build_action_row(row)

func _is_employee_card_key(key: String) -> bool:
	if not _staff_cards_active:
		return false
	if key == "tech_hire" or key == "cashier_hire":
		return true
	for prefix in ["tech_promo_", "tech_max_", "cashier_promo_", "cashier_max_"]:
		if key.begins_with(prefix):
			return true
	return false

func _employee_role_type(key: String) -> String:
	return "cashier" if key.begins_with("cashier_") else "technician"

func _employee_counts(role_type: String) -> Array:
	if role_type == "cashier":
		return [game.hired_cashier_count(), game.max_cashiers()]
	return [game.hired_tech_count(), game.max_technicians()]

func _employee_button(node_name: String, action_key: String, act: Callable, no_autosave: bool, danger: bool, label: String, price: String, button_text: String, can_act: bool, is_locked: bool, status: String, active: bool, armed: bool, min_size: Vector2) -> Button:
	var btn := Button.new()
	btn.name = node_name
	btn.custom_minimum_size = min_size
	btn.focus_mode = Control.FOCUS_ALL
	var action_txt := button_text
	var btn_kind := "green"
	if is_locked:
		action_txt = status.to_upper() if status != "" else "BLOQUÉ"
		btn_kind = "disabled"
	elif danger:
		btn_kind = "red"
	elif active:
		btn_kind = "active"
	elif not can_act:
		btn_kind = "disabled"
	if armed:
		action_txt = "CONFIRMER"
		btn_kind = "armed"
	btn.disabled = is_locked or not can_act
	_style_pet_button(btn, btn_kind, 8.0, 4.0)
	var bvb := VBoxContainer.new()
	bvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bvb.alignment = BoxContainer.ALIGNMENT_CENTER
	bvb.add_theme_constant_override("separation", 1)
	btn.add_child(bvb)
	bvb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Le bas de la texture PET porte une lèvre plus sombre : on remonte le texte.
	bvb.offset_bottom = -5.0
	var action_lbl := _mk_label(action_txt, 12, _pet_button_fg(btn_kind))
	action_lbl.name = "ActionLabel"
	action_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	bvb.add_child(action_lbl)
	if price != "" and not is_locked:
		var prow := HBoxContainer.new()
		prow.alignment = BoxContainer.ALIGNMENT_CENTER
		prow.add_theme_constant_override("separation", 4)
		prow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bvb.add_child(prow)
		prow.add_child(_pet_icon_rect("coin", _pet_button_fg(btn_kind), 13.0))
		var pl := _mk_bold_label(price, 13, _pet_button_fg(btn_kind))
		pl.name = "PriceLabel"
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		prow.add_child(pl)
	if not is_locked and can_act and act.is_valid():
		btn.pressed.connect(_on_row_pressed.bind(action_key, act, no_autosave, danger, label, price, button_text, _row_in_room))
	return btn

func _build_employee_card(row: Dictionary) -> void:
	## Carte employé regroupée : une carte par employé (promotion + licenciement),
	## effectif et salaires neutres, alerte orange réservée aux vrais blocages.
	var key := str(row.get("key", ""))
	var state := str(row.get("state", "action"))
	var title := str(row.get("title", ""))
	var subtitle := str(row.get("subtitle", ""))
	var price := str(row.get("price", ""))
	var button_text := str(row.get("button", "OK"))
	var can_act := bool(row.get("can_act", false)) and state != "locked"
	var reason := str(row.get("reason", ""))
	var active := bool(row.get("active", false))
	var danger := bool(row.get("danger", false))
	var no_autosave := bool(row.get("no_autosave", false))
	var act: Callable = row.get("action", Callable())
	var status := str(row.get("status", ""))
	var role_type := str(row.get("emp_category", _employee_role_type(key)))
	var counts := _employee_counts(role_type)
	if row.has("hired") and row.has("cap"):
		counts = [int(row.get("hired", counts[0])), int(row.get("cap", counts[1]))]
	var hired := int(counts[0])
	var cap := int(counts[1])
	var wage_txt := game.fmt_money(float(row.get("wage", 0.0))) if row.has("wage") else ""
	var is_hire := key == "tech_hire" or key == "cashier_hire"
	var maxed := bool(row.get("maxed", false)) or (state != "locked" and status == "Grade max")
	var sec_key := str(row.get("secondary_key", ""))
	var sec_act: Callable = row.get("secondary_action", Callable())
	var sec_title := str(row.get("secondary_title", "Licencier"))
	var sec_sub := str(row.get("secondary_subtitle", ""))
	var sec_price := str(row.get("secondary_price", ""))
	var sec_button := str(row.get("secondary_button", "LICENCIER"))
	var has_secondary := sec_key != "" and sec_act.is_valid()
	var primary_armed := confirm_key == key
	var secondary_armed := has_secondary and confirm_key == sec_key
	var card := PanelContainer.new()
	card.name = "Row_" + key
	var armed_row := primary_armed or secondary_armed
	card.add_theme_stylebox_override("panel", _sb(C_PET_NAVY, C_PET_ORANGE if armed_row else C_PET_BLUE_DARK, 1 if armed_row else 0, 12, 8.0, false))
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	if state != "locked" and not maxed and can_act:
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.gui_input.connect(_on_row_body_input.bind(card, _on_row_pressed.bind(key, act, no_autosave, danger, title, price, button_text, _row_in_room)))
	_rows_target().add_child(card)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 7)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(hb)
	var avatar := PanelContainer.new()
	avatar.name = "Avatar"
	# Portrait vectoriel original : technicien (casque + gilet) ou caissier (casquette + micro).
	avatar.custom_minimum_size = Vector2(46, 46)
	avatar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	avatar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var avatar_bg := C_PET_PORTRAIT_TECH if role_type == "technician" else C_PET_PORTRAIT_CASHIER
	avatar.add_theme_stylebox_override("panel", _sb(avatar_bg, C_MGMT_BORDER, 1, 10, 2.0, false))
	hb.add_child(avatar)
	var portrait := HudPortrait.new(role_type)
	portrait.name = "Portrait"
	avatar.add_child(portrait)
	var center := VBoxContainer.new()
	center.add_theme_constant_override("separation", 2)
	center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(center)
	var title_lbl := _mk_bold_label(title, 15, C_PET_TEXT, true)
	title_lbl.name = "Title"
	center.add_child(title_lbl)
	center.add_child(_mk_label(subtitle.trim_prefix("Salaire %s/min · " % wage_txt), 13, C_PET_SUBTEXT, true))
	var warning_on := state != "locked" and not maxed and not can_act and reason != ""
	if warning_on:
		var reason_row := HBoxContainer.new()
		reason_row.name = "ReasonRow"
		reason_row.add_theme_constant_override("separation", 5)
		reason_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		center.add_child(reason_row)
		var tri := HudGlyph.new("warning", C_WARN, 13.0)
		tri.name = "AlertTriangle"
		reason_row.add_child(tri)
		var rl := _mk_label(reason, 12, C_WARN, true)
		rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		reason_row.add_child(rl)
	var info_row := HBoxContainer.new()
	info_row.name = "InfoRow"
	info_row.add_theme_constant_override("separation", 8)
	info_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(info_row)
	if is_hire:
		info_row.add_child(_pet_icon_rect("people", C_PET_GOLD, 14.0))
		var eff_lbl := _mk_label("%d/%d" % [hired, cap], 12, C_PET_GOLD)
		eff_lbl.name = "EffectifLabel"
		info_row.add_child(eff_lbl)
	if wage_txt != "":
		info_row.add_child(_pet_icon_rect("coin", C_PET_GOLD, 14.0))
		var wage_lbl := _mk_label("-%s/min" % wage_txt, 12, C_PET_GOLD)
		wage_lbl.name = "WageLabel"
		info_row.add_child(wage_lbl)
	var buttons_box := HBoxContainer.new()
	buttons_box.add_theme_constant_override("separation", 5)
	buttons_box.custom_minimum_size.x = 116.0
	buttons_box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buttons_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(buttons_box)
	if has_secondary:
		var primary_btn: Button
		if maxed:
			primary_btn = _employee_button("EmployeeButton", key, Callable(), no_autosave, false, title, "", button_text, false, false, "Grade max", false, false, Vector2(116, 38))
			primary_btn.tooltip_text = "Grade maximal atteint."
		else:
			primary_btn = _employee_button("EmployeeButton", key, act, no_autosave, danger, title, price, button_text, can_act, false, status, active, primary_armed, Vector2(116, 44))
			primary_btn.tooltip_text = reason if (not can_act and reason != "") else title
		primary_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		buttons_box.add_child(primary_btn)
		var fire_btn := _employee_button("FireButton", sec_key, sec_act, bool(row.get("secondary_no_autosave", false)), bool(row.get("secondary_danger", true)), sec_title, sec_price, sec_button, true, false, "", false, secondary_armed, Vector2(116, 36))
		if not secondary_armed:
			_style_button(fire_btn, C_PET_NAVY, C_PET_TEXT, C_MGMT_BORDER)
			var label := fire_btn.find_child("ActionLabel", true, false) as Label
			label.text = "Licencier"
		fire_btn.custom_minimum_size = Vector2(102, 44)
		fire_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fire_btn.tooltip_text = sec_title if sec_sub == "" else "%s — %s" % [sec_title, sec_sub]
		buttons_box.add_child(fire_btn)
	else:
		var single := _employee_button("EmployeeButton", key, act, no_autosave, danger, title, price, button_text, can_act, state == "locked", status, active, primary_armed, Vector2(116, 46))
		single.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		single.tooltip_text = subtitle if state == "locked" else (reason if (not can_act and reason != "") else title)
		buttons_box.add_child(single)

func _status_color(status: String) -> Color:
	match status:
		"En cours":
			return C_GOLD
		"Validée", "Possédé":
			return C_MINT
		"Niveau max":
			return C_CYAN_SOFT
		"Complet":
			return C_PET_GOLD
		_:
			return C_PET_SUBTEXT

func _row_icon_tile(row: Dictionary) -> PanelContainer:
	var key := str(row.get("key", ""))
	var status := str(row.get("status", ""))
	var dim := status == "Bloqué"
	var icon: Array = TAB_ICONS.get(active_tab, ["gear", C_MUTED])
	if dim:
		icon = ["lock", C_MUTED]
	elif status in ["Possédé", "Validée", "Niveau max"]:
		icon = ["check", C_MINT]
	elif key.begins_with("desk_"):
		icon = ["coin", C_GOLD]
	elif key.begins_with("training_"):
		icon = ["level", C_CYAN_SOFT]
	elif key.begins_with("sys_"):
		match key:
			"sys_day", "sys_clear": icon = ["sun", C_GOLD]
			"sys_dusk": icon = ["sun", C_ORANGE]
			"sys_night": icon = ["sleep", C_CYAN_SOFT]
			"sys_fog": icon = ["fog", C_MUTED]
			"sys_rain": icon = ["rain", C_CYAN]
			"sys_storm": icon = ["bolt", C_GOLD]
	var glyph_kind := str(icon[0])
	var accent: Color = icon[1]
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(38, 38)
	p.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# Tuile sombre arrondie procédurale derrière le pictogramme vectoriel.
	var bg := Color(0.09, 0.13, 0.22, 0.95) if dim else Color(accent.r * 0.28, accent.g * 0.28, accent.b * 0.34, 0.96)
	var border := Color(0.17, 0.27, 0.40, 0.95) if dim else Color(accent.r, accent.g, accent.b, 0.65)
	p.add_theme_stylebox_override("panel", _sb(bg, border, 0, 8, 5.0, false))
	if glyph_kind.begins_with("nav_"):
		p.add_child(NavIcon.new(glyph_kind, 26.0))
	else:
		p.add_child(HudGlyph.new(glyph_kind, accent, 24.0))
	return p

func _build_locked_row(row: Dictionary) -> void:
	var key := str(row.get("key", ""))
	var card := PanelContainer.new()
	card.name = "Row_" + key
	var card_bg := C_PANEL_LOCKED
	var card_border := Color(0.17, 0.27, 0.40)
	card.add_theme_stylebox_override("panel", _sb(card_bg, card_border, 0, 10, 10.0, false))
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	_rows_target().add_child(card)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 7)
	card.add_child(hb)
	hb.add_child(_row_icon_tile(row))
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 1)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hb.add_child(left)
	left.add_child(_mk_bold_label(str(row.get("title", "")), 16, C_TEXT, true))
	var details := _mk_label(str(row.get("subtitle", "")), 14, C_PET_SUBTEXT, true)
	left.add_child(details)
	var price := str(row.get("price", ""))
	if price != "":
		left.add_child(_mk_label(price, 14, C_GOLD, true))
	if row.has("contract_progress") and row.has("contract_id"):
		var cid := str(row.get("contract_id", ""))
		var def := game.contract_by_id(cid)
		if not def.is_empty():
			_contract_timer_labels[cid] = details
			var bar := _mk_bar(C_GOLD, 6.0)
			bar.max_value = maxf(1.0, float(def.get("required", 1)))
			bar.value = float(int(row.get("contract_progress", 0)))
			left.add_child(bar)
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 78.0
	right.alignment = BoxContainer.ALIGNMENT_BEGIN
	hb.add_child(right)
	var status := _mk_label(str(row.get("status", "")), 12, _status_color(str(row.get("status", ""))))
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(status)

func _build_action_row(row: Dictionary) -> void:
	var key := str(row.get("key", ""))
	var title := str(row.get("title", ""))
	var subtitle := str(row.get("subtitle", ""))
	var price := str(row.get("price", ""))
	var button_text := str(row.get("button", "OK"))
	var can_act := bool(row.get("can_act", false))
	var reason := str(row.get("reason", ""))
	var active := bool(row.get("active", false))
	var danger := bool(row.get("danger", false))
	var no_autosave := bool(row.get("no_autosave", false))
	var act: Callable = row.get("action", Callable())
	var card := PanelContainer.new()
	card.name = "Row_" + key
	var armed_row := confirm_key == key
	card.add_theme_stylebox_override("panel", _sb(C_PET_NAVY, C_GOLD if armed_row else C_BORDER, 1 if armed_row else 0, 10, 10.0, false))
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	if can_act:
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.gui_input.connect(_on_row_body_input.bind(card, _on_row_pressed.bind(key, act, no_autosave, danger, title, price, button_text, _row_in_room)))
	_rows_target().add_child(card)
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 7)
	hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(hb)
	hb.add_child(_row_icon_tile(row))
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 1)
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(left)
	left.add_child(_mk_bold_label(title, 16, C_TEXT, true))
	left.add_child(_mk_label(subtitle, 14, C_PET_SUBTEXT, true))
	if not can_act and reason != "":
		left.add_child(_mk_label(reason, 13, C_WARN, true))
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 4)
	right.custom_minimum_size.x = 135.0
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(right)
	if price != "":
		var pl := _mk_label(price, 12, C_GOLD if can_act else C_MUTED, true)
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		right.add_child(pl)
	var btn := Button.new()
	btn.name = "ActionButton"
	btn.custom_minimum_size = Vector2(135, 42)
	btn.add_theme_font_override("font", _bold_font())
	btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	btn.disabled = not can_act
	btn.tooltip_text = reason if (not can_act and reason != "") else title
	var is_armed := confirm_key == key
	if is_armed:
		btn.text = "CONFIRMER"
		if danger:
			_style_button(btn, Color(0.82, 0.22, 0.22), C_WHITE, C_WHITE_WARM, 13, 7, 5)
		else:
			_style_button(btn, C_ORANGE, C_ON_ACCENT, C_WHITE_WARM, 13, 7, 5)
	elif danger:
		btn.text = button_text
		_style_button(btn, Color(0.42, 0.12, 0.14), C_WHITE_WARM, Color(0.85, 0.32, 0.32), 13, 7, 5)
	elif active:
		btn.text = button_text
		_style_button(btn, C_ROW_ACTIVE, Color(0.95, 1.0, 0.97), Color(0.72, 0.97, 0.84), 13, 7, 5)
	else:
		btn.text = button_text
		_style_button(btn, C_BLUE, C_WHITE, C_BORDER_BLUE, 13, 7, 5)
	btn.pressed.connect(_on_row_pressed.bind(key, act, no_autosave, danger, title, price, button_text, _row_in_room))
	right.add_child(btn)

func _clear_armed() -> void:
	confirm_key = ""
	_armed_action = Callable()
	_armed_no_autosave = false
	_armed_danger = false
	_armed_label = ""
	_armed_price = ""
	if confirm_panel != null:
		confirm_panel.visible = false

func _refresh_confirm_panel() -> void:
	if confirm_panel == null:
		return
	var armed := confirm_key != ""
	confirm_panel.visible = armed
	if not armed:
		return
	confirm_title.text = "Confirmer : %s" % _armed_label
	confirm_price.text = _armed_price
	confirm_price.visible = _armed_price != ""
	if _armed_danger:
		_style_button(confirm_ok, Color(0.62, 0.11, 0.12), _pet_button_fg("red"), Color(1.0, 0.45, 0.47), 12, 8, 7)
		_style_pet_button(confirm_ok, "red", 8.0, 7.0)
	else:
		_style_button(confirm_ok, C_PET_GREEN, _pet_button_fg("green"), Color(0.66, 0.95, 0.62), 12, 8, 7)
		_style_pet_button(confirm_ok, "green", 8.0, 7.0)

func _cancel_armed() -> void:
	if confirm_key == "":
		return
	_clear_armed()
	if menu_open:
		_rebuild_menu_rows(true)
	elif room_panel != null and room_panel.visible:
		_refresh_room_panel(true)

func _on_row_body_input(event: InputEvent, card: Control, action: Callable) -> void:
	# Attendre le relâchement sur la carte. Un glissement pour défiler ne doit
	# ni armer ni confirmer un achat, même si le doigt revient au point de départ.
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		card.set_meta("press_position", event.global_position)
		return
	if not (event is InputEventMouse) or not card.has_meta("press_position"):
		return
	var start: Vector2 = card.get_meta("press_position")
	if start.distance_to(event.global_position) > 8.0:
		card.remove_meta("press_position")
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		card.remove_meta("press_position")
		if not event.canceled and Rect2(Vector2.ZERO, card.size).has_point(event.position):
			card.accept_event()
			action.call()

func _on_row_pressed(key: String, act: Callable, no_autosave: bool, danger: bool, label: String = "", price: String = "", _button_text: String = "", in_room: bool = false) -> void:
	if game == null:
		return
	# Confirmation en deux temps : le premier clic arme l'action, le second l'exécute
	# (ou le bouton CONFIRMER de la barre de confirmation du menu).
	if confirm_key != key:
		confirm_key = key
		_armed_action = act
		_armed_no_autosave = no_autosave
		_armed_danger = danger
		_armed_label = label if label != "" else key
		_armed_price = price
		if in_room:
			# Ligne du personnel dans la fiche pièce : pas de barre du menu, la fiche se
			# reconstruit avec le bouton armé « CONFIRMER ». Un achat armé est annulé.
			_room_armed = ""
			_refresh_room_panel(true)
		else:
			_refresh_confirm_panel()
			_rebuild_menu_rows(true)
		return
	_confirm_armed()

func _confirm_armed() -> void:
	if game == null or confirm_key == "":
		return
	var act := _armed_action
	var no_autosave := _armed_no_autosave
	_clear_armed()
	var ok := false
	if act.is_valid():
		var res = act.call()
		ok = bool(res)
	if game == null:
		return
	if ok and not no_autosave:
		game.save_after_action()
	_ui_dirty = false
	if not menu_open and room_panel != null and room_panel.visible and current_room_id != "":
		# Confirmation depuis la fiche pièce : on la reconstruit en gardant le défilement
		# puis _refresh_all la trouve déjà à jour.
		_room_panel_sig = ""
		_refresh_room_panel(true)
	_refresh_all()
