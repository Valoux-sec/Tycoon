extends "res://scripts/hud_rooms.gd"
## Panneau partagé par Atelier, Contrats et les options d'ambiance.
## Les fiches de personnel et de caisse sont intégrées à la grille de la pièce.

var _contract_timer_labels := {}
var _selected_key := ""
var _rendered_menu := ""
var _tabs_grid: GridContainer


func _build_menu() -> void:
	menu_panel = PanelContainer.new()
	menu_panel.name = "MenuPanel"
	menu_panel.add_theme_stylebox_override("panel", _sb(C_PET_ROOM_BG, C_MGMT_BORDER, 0, 18, 10.0, true))
	menu_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(menu_panel)
	_place(menu_panel, Control.PRESET_FULL_RECT, 12, MENU_TOP_OFFSET, -12, NAV_TOP_OFFSET)
	menu_panel.visible = false
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	menu_panel.add_child(vb)
	# Le bandeau sert de sélecteur. Aucun doublon avec les trois destinations du bas.
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	vb.add_child(header)
	_tabs_grid = GridContainer.new()
	_tabs_grid.name = "TabsGrid"
	_tabs_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs_grid.add_theme_constant_override("h_separation", 6)
	header.add_child(_tabs_grid)
	header.add_child(_mk_close_button("MenuCloseButton", "Fermer le menu", _close_menu))
	for i in TABS.size():
		var tab_def: Array = TABS[i]
		var btn := Button.new()
		btn.text = str(tab_def[1])
		btn.custom_minimum_size = Vector2(0, 68)
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_switch_tab.bind(str(tab_def[0])))
		_tabs_grid.add_child(btn)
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

func _fit_menu_to_content() -> void:
	if not menu_open or not menu_panel.visible:
		return
	# Conserver les onglets et la confirmation visibles, seules les lignes défilent.
	var fixed_height := menu_panel.get_combined_minimum_size().y - menu_scroll.get_combined_minimum_size().y
	var height := ceilf(fixed_height + rows_box.get_combined_minimum_size().y)
	menu_panel.offset_top = maxf(MENU_TOP_OFFSET, root.size.y + NAV_TOP_OFFSET - minf(height, 670.0))

func _refresh_contract_timers() -> void:
	# La simulation ne signale que les événements. Le compte à rebours continue entre eux.
	for cid in _contract_timer_labels:
		if game.contracts_active.has(cid):
			var label: Label = _contract_timer_labels[cid]
			label.text = GameMenus.active_contract_text(game, game.contract_by_id(cid), game.contracts_active[cid])

func _refresh_tab_styles() -> void:
	var workshop := active_tab in WORKSHOP_TABS
	_tabs_grid.columns = WORKSHOP_TABS.size() if workshop else 1
	for tab in tab_buttons:
		var b: Button = tab_buttons[tab]
		var on: bool = tab == active_tab
		b.visible = tab in WORKSHOP_TABS if workshop else on
		_style_button(b, C_PET_BLUE_DARK if on else C_PET_CARD, C_WHITE if on else C_MUTED, Color.TRANSPARENT, 18, 3, 5)
		b.add_theme_font_override("font", _bold_font())

func _switch_tab(tab: String) -> void:
	if not tab_buttons.has(tab):
		return
	if tab in WORKSHOP_TABS:
		_last_workshop_tab = tab
	active_tab = tab
	_selected_key = ""
	_clear_armed()
	_refresh_tab_styles()
	if menu_open:
		(tab_buttons[active_tab] as Button).grab_focus()
	_rebuild_menu_rows(false)
	_refresh_bottom_nav()

func _rebuild_menu_rows(keep_scroll: bool = true) -> void:
	if rows_box == null or game == null:
		return
	var rows := game.get_menu_rows(active_tab)
	# Les secondes des contrats sont mises à jour séparément. Éviter de détruire
	# les boutons au moindre changement d'argent ou de réputation.
	var extension := _next_extension() if active_tab == "shop" else {}
	var sig := active_tab + "|" + _selected_key + "|" + str(extension.get("id", ""))
	var choices: Array = []
	for row in rows:
		if row.type == "row":
			choices.append(row)
		sig += str([row.get("key"), row.title, row.get("contract_progress", row.get("subtitle")), row.get("price"), row.get("can_act"), row.get("status"), row.get("active"), row.get("reason")])
	_menu_dirty = false
	if keep_scroll and sig == _rendered_menu:
		return
	_rendered_menu = sig
	var sv := menu_scroll.scroll_vertical if keep_scroll else 0
	var focus_row := _focused_row_name()
	_contract_timer_labels.clear()
	_clear_children(rows_box)
	if active_tab == "system":
		_build_ambiance(rows)
	elif active_tab == "shop":
		for row in rows:
			if row.type == "info":
				_build_row(row)
			elif row.type == "row":
				_build_feature(row)
		if not extension.is_empty():
			_build_room_shortcut(extension)
	elif choices.is_empty():
		for row in rows:
			_build_row(row)
	else:
		var key := _selected_key
		if not choices.any(func(row): return row.key == key):
			key = GameMenus.suggested_key(choices)
		for row in choices:
			if row.key == key:
				_build_feature(row)
				break
		_build_choice_grid(choices, key)
	menu_scroll.set_deferred("scroll_vertical", sv)
	if focus_row != "":
		var focus_node := rows_box.find_child(focus_row, true, false)
		var focus_btn := _first_button_in(focus_node)
		if focus_btn != null and not focus_btn.disabled:
			focus_btn.grab_focus()
	_fit_menu_to_content.call_deferred()

func _next_extension() -> Dictionary:
	for room in game.c.rooms:
		if game.can_unlock_room(room.id):
			return room
	return {}

func _build_room_shortcut(room: Dictionary) -> void:
	var visit := Button.new()
	visit.name = "InspectRoom"
	visit.text = "Voir la pièce · %s  ›" % room.name
	visit.custom_minimum_size.y = 68
	_style_button(visit, C_PET_CARD, C_BAR_INCOME, Color.TRANSPARENT, 18)
	visit.pressed.connect(open_room.bind(str(room.id)))
	rows_box.add_child(visit)

func _build_ambiance(rows: Array) -> void:
	var line: HBoxContainer
	for row in rows:
		if row.type == "section":
			_build_row(row)
			line = HBoxContainer.new()
			line.add_theme_constant_override("separation", 6)
			rows_box.add_child(line)
		else:
			var btn := Button.new()
			btn.text = str(row.button).capitalize()
			btn.name = "Row_" + str(row.key)
			btn.custom_minimum_size.y = 76
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_style_button(btn, C_PET_TAB_SELECTED if row.active else C_PET_CARD, C_PET_DARK if row.active else C_TEXT, Color.TRANSPARENT, 17, 4)
			btn.pressed.connect(_run_action.bind(row))
			line.add_child(btn)

func _build_feature(row: Dictionary) -> void:
	var key := str(row.key)
	var card := PanelContainer.new()
	card.name = "Row_" + key
	card.add_theme_stylebox_override("panel", _sb(C_PET_NAVY, Color.TRANSPARENT, 0, 12, 12))
	rows_box.add_child(card)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	card.add_child(line)
	line.add_child(_feature_icon(GameMenus.tile_info(key)[1]))
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	line.add_child(info)
	info.add_child(_mk_bold_label(row.title, 24, C_PET_TEXT, true))
	var details := _mk_label(row.subtitle, 20, C_PET_SUBTEXT, true)
	info.add_child(details)
	if row.has("contract_id"):
		_contract_timer_labels[row.contract_id] = details
		var bar := _mk_bar(C_BAR_INCOME, 9.0)
		bar.max_value = row.contract_required
		bar.value = row.contract_progress
		info.add_child(bar)
	if row.state == "locked":
		if row.price != "":
			info.add_child(_mk_bold_label(row.price, 20, C_GOLD, true))
		return
	if not row.can_act and row.reason != "":
		info.add_child(_mk_label(row.reason, 19, C_WARN, true))
	var btn := _big_pet_button("ActionButton", row.button, row.price, "normal" if row.can_act else "disabled", Vector2(172, 82))
	btn.disabled = not row.can_act
	if row.can_act:
		btn.pressed.connect(_run_action.bind(row))
	line.add_child(btn)

func _run_action(row: Dictionary) -> void:
	if not menu_open or not row.can_act or not row.action.is_valid():
		return
	if active_tab != "system" and not _accept_purchase_tap():
		return
	if row.action.call():
		if not row.no_autosave:
			game.save_after_action()
		_selected_key = ""
		_ui_dirty = false
		_refresh_all()

func _select_choice(key: String) -> void:
	_selected_key = key
	_rebuild_menu_rows(false)

func _build_choice_grid(choices: Array, selected: String) -> void:
	if active_tab == "workbenches":
		rows_box.add_child(_mk_bold_label("Établis · %d / %d" % [game.bench_levels.size(), game.max_benches()], 17, C_MUTED))
	elif active_tab == "contracts":
		rows_box.add_child(_mk_bold_label("Contrats terminés · %d / %d" % [game.contracts_completed.size(), game.c.contracts.size()], 17, C_MUTED))
	var grid := GridContainer.new()
	grid.name = "Choices"
	grid.columns = mini(5, choices.size())
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	rows_box.add_child(grid)
	for row in choices:
		var key := str(row.key)
		var meta := GameMenus.tile_info(key)
		var owned := str(row.get("status", "")) in ["Possédé", "Validée", "Niveau max"]
		var locked: bool = row.get("status") == "Bloqué"
		var current := key == selected
		var btn := Button.new()
		btn.name = "Choice_" + key
		btn.custom_minimum_size.y = 94
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.tooltip_text = row.title
		btn.pressed.connect(_select_choice.bind(key))
		var available: bool = row.can_act or row.has("contract_id")
		_style_room_tab(btn, current, owned, available)
		grid.add_child(btn)
		var stack := VBoxContainer.new()
		stack.alignment = BoxContainer.ALIGNMENT_CENTER
		stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
		btn.add_child(stack)
		stack.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var fg := C_PET_TILE_ICON if current else (C_PET_TEXT if available or owned else C_TILE_UNAVAILABLE)
		var kind := "check" if owned else ("clock" if row.has("contract_id") else str(meta[1]))
		var icon := HudGlyph.new(kind, fg, 37)
		icon.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		stack.add_child(icon)
		var caption := _mk_bold_label(str(meta[0]), 18, fg)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stack.add_child(caption)
		if locked or row.can_act:
			var mark := HudGlyph.new("lock" if locked else "cross", C_PET_TILE_ICON if current else (C_MUTED if locked else C_BAR_INCOME), 16)
			btn.add_child(mark)
			_place(mark, Control.PRESET_TOP_RIGHT, -22, 6, -6, 22)

func _focused_row_name() -> String:
	if not is_inside_tree():
		return ""
	var n: Node = get_viewport().gui_get_focus_owner()
	while n != null and n != rows_box:
		if n is Control and (str(n.name).begins_with("Row_") or str(n.name).begins_with("Choice_")):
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

func _build_row(row: Dictionary) -> void:
	var kind := str(row.type)
	if kind == "section":
		var sec := _mk_bold_label(str(row.get("title", "")), 16, C_GOLD)
		sec.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		rows_box.add_child(sec)
		return
	if kind == "info":
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", _sb(C_PET_ROOM_BG, C_MGMT_BORDER, 0, 10, 7.0, false))
		p.mouse_filter = Control.MOUSE_FILTER_STOP
		rows_box.add_child(p)
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 1)
		p.add_child(vb)
		vb.add_child(_mk_bold_label(str(row.get("title", "")), 19, C_PET_TEXT, true))
		vb.add_child(_mk_label(str(row.get("subtitle", "")), 16, C_PET_SUBTEXT, true))
		return

func _build_staff_selection(target: VBoxContainer, row: Dictionary) -> void:
	if row.has("emp_category"):
		_build_employee_card(target, row)
	else:
		_build_desk_card(target, row)

func _employee_button(row: Dictionary, secondary: bool = false) -> Button:
	var node_name := "FireButton" if secondary else "EmployeeButton"
	var action_key := str(row.secondary_key if secondary else row.key)
	var button_text := "Licencier" if secondary else str(row.button)
	var price := "" if secondary else str(row.price)
	var is_locked: bool = not secondary and row.state == "locked"
	var status := str(row.get("status", ""))
	var can_act: bool = secondary or row.can_act
	var armed: bool = confirm_key == action_key
	var btn := Button.new()
	btn.name = node_name
	btn.custom_minimum_size = Vector2(172, 64 if secondary else 78)
	btn.focus_mode = Control.FOCUS_ALL
	var action_txt := button_text
	var btn_kind := "green"
	if is_locked:
		action_txt = status.to_upper() if status != "" else "BLOQUÉ"
		btn_kind = "disabled"
	elif secondary:
		btn_kind = "red"
	elif not can_act:
		btn_kind = "disabled"
	if armed:
		action_txt = "CONFIRMER"
		btn_kind = "armed"
	btn.disabled = is_locked or not can_act
	if secondary and not armed:
		_style_button(btn, C_PET_NAVY, C_PET_TEXT, C_MGMT_BORDER)
	else:
		_style_pet_button(btn, btn_kind, 8.0, 4.0)
	var bvb := VBoxContainer.new()
	bvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bvb.alignment = BoxContainer.ALIGNMENT_CENTER
	bvb.add_theme_constant_override("separation", 1)
	btn.add_child(bvb)
	bvb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Le bas de la texture PET porte une lèvre plus sombre : on remonte le texte.
	bvb.offset_bottom = -5.0
	var action_lbl := _mk_bold_label(action_txt, 18, _pet_button_fg(btn_kind))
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
		var pl := _mk_bold_label(price, 20, _pet_button_fg(btn_kind))
		pl.name = "PriceLabel"
		pl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		pl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		prow.add_child(pl)
	if not btn.disabled:
		btn.pressed.connect(_on_row_pressed.bind(action_key))
	return btn

func _build_employee_card(target: VBoxContainer, row: Dictionary) -> void:
	var key := str(row.key)
	var state := str(row.get("state", "action"))
	var title := str(row.get("title", ""))
	var subtitle := str(row.get("subtitle", ""))
	var can_act: bool = row.can_act and state != "locked"
	var reason := str(row.reason)
	var role_type := str(row.emp_category)
	var wage_txt := game.fmt_money(float(row.get("wage", 0.0))) if row.has("wage") else ""
	var is_hire := not row.has("employee_id")
	var maxed := bool(row.get("maxed", false))
	var primary_armed := confirm_key == key
	var secondary_armed: bool = confirm_key != "" and confirm_key == row.get("secondary_key", "")
	var card := PanelContainer.new()
	card.name = "Row_" + key
	var armed_row := primary_armed or secondary_armed
	card.add_theme_stylebox_override("panel", _sb(C_PET_NAVY, C_PET_ORANGE if armed_row else C_PET_BLUE_DARK, 1 if armed_row else 0, 12, 8.0, false))
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	if state != "locked" and not maxed and can_act:
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.gui_input.connect(_on_row_body_input.bind(card, _on_row_pressed.bind(key)))
	target.add_child(card)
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
	var title_lbl := _mk_bold_label(title, 22, C_PET_TEXT, true)
	title_lbl.name = "Title"
	center.add_child(title_lbl)
	var detail := str(row.get("detail", subtitle.trim_prefix("Salaire %s/min · " % wage_txt)))
	center.add_child(_mk_label(detail, 20, C_PET_SUBTEXT, true))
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
		var rl := _mk_label(reason, 18, C_WARN, true)
		rl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		reason_row.add_child(rl)
	var info_row := HBoxContainer.new()
	info_row.name = "InfoRow"
	info_row.add_theme_constant_override("separation", 8)
	info_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.add_child(info_row)
	if is_hire:
		info_row.add_child(_pet_icon_rect("people", C_PET_GOLD, 14.0))
		var eff_lbl := _mk_label("%d/%d" % [row.hired, row.cap], 18, C_PET_GOLD)
		eff_lbl.name = "EffectifLabel"
		info_row.add_child(eff_lbl)
	if wage_txt != "":
		info_row.add_child(_pet_icon_rect("coin", C_PET_GOLD, 14.0))
		var wage_lbl := _mk_label(str(row.get("wage_label", "%s/min" % wage_txt)), 19, C_PET_GOLD)
		wage_lbl.name = "WageLabel"
		info_row.add_child(wage_lbl)
	var buttons := VBoxContainer.new()
	buttons.add_theme_constant_override("separation", 6)
	buttons.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	buttons.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hb.add_child(buttons)
	var primary := _employee_button(row)
	primary.tooltip_text = reason if not can_act and reason != "" else title
	buttons.add_child(primary)
	if row.has("secondary_key"):
		var fire := _employee_button(row, true)
		fire.tooltip_text = "%s — %s" % [row.secondary_title, row.secondary_subtitle]
		buttons.add_child(fire)

func _build_desk_card(target: VBoxContainer, row: Dictionary) -> void:
	var card := PanelContainer.new()
	card.name = "Row_" + str(row.key)
	card.add_theme_stylebox_override("panel", _sb(C_PET_NAVY, C_GOLD, 1 if confirm_key == row.key else 0, 12, 10))
	target.add_child(card)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 10)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(line)
	line.add_child(_feature_icon("cash_desk"))
	var info := VBoxContainer.new()
	info.mouse_filter = Control.MOUSE_FILTER_IGNORE
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(info)
	info.add_child(_mk_bold_label(row.title, 22, C_PET_TEXT, true))
	info.add_child(_mk_label(row.subtitle, 20, C_PET_SUBTEXT, true))
	if row.state == "locked":
		return
	if row.can_act:
		card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		card.gui_input.connect(_on_row_body_input.bind(card, _on_row_pressed.bind(row.key)))
	elif row.reason != "":
		info.add_child(_mk_label(row.reason, 18, C_WARN, true))
	var btn := Button.new()
	btn.name = "ActionButton"
	btn.custom_minimum_size = Vector2(172, 78)
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var armed: bool = confirm_key == row.key
	btn.text = "CONFIRMER" if armed else "%s\n%s" % [row.button, game.fmt_money(row.cost)]
	btn.disabled = not row.can_act
	_style_pet_button(btn, "armed" if armed else ("green" if row.can_act else "disabled"), 8, 4)
	btn.add_theme_font_size_override("font_size", 18)
	btn.pressed.connect(_on_row_pressed.bind(row.key))
	line.add_child(btn)

func _clear_armed() -> void:
	confirm_key = ""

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

func _on_row_pressed(key: String) -> void:
	if game == null or not room_panel.visible or not _staff_tiles.has(_room_selected_item):
		return
	var selected: Dictionary = _staff_tiles[_room_selected_item]
	if key != selected.get("secondary_key", "") and (key != selected.key or not selected.can_act):
		return
	if confirm_key == key:
		_confirm_armed()
		return
	confirm_key = key
	_refresh_room_panel(true)

func _confirm_armed() -> void:
	if game == null or confirm_key == "":
		return
	var selection: Dictionary = _staff_tiles.get(_room_selected_item, {})
	var role := str(selection.get("emp_category", ""))
	var emp_id := str(selection.get("employee_id", ""))
	var action_key := confirm_key
	var secondary: bool = action_key == selection.get("secondary_key", "")
	var act: Callable = selection.get("secondary_action" if secondary else "action", Callable())
	var no_autosave := bool(selection.get("secondary_no_autosave" if secondary else "no_autosave", false))
	_clear_armed()
	var ok := false
	if act.is_valid():
		var res = act.call()
		ok = bool(res)
	if game == null:
		return
	if ok and not no_autosave:
		game.save_after_action()
	if ok and role != "":
		# Après recrutement ou promotion, garder le même employé, même si sa clé change.
		var employees := game.cashier_employees() if role == "cashier" else game.tech_employees()
		if action_key.ends_with("_hire") and not employees.is_empty():
			emp_id = str(employees.back().id)
		_room_selected_item = "cashier_hire" if role == "cashier" else "tech_hire"
		for row in game.get_room_staff_rows(current_room_id):
			if row.get("employee_id", "") == emp_id and emp_id != "":
				_room_selected_item = str(row.key)
				break
	elif ok and action_key == "desk_upgrade":
		_room_selected_item = "desk_max"
	_ui_dirty = false
	if not menu_open and room_panel != null and room_panel.visible and current_room_id != "":
		# Confirmation depuis la fiche pièce : on la reconstruit en gardant le défilement
		# puis _refresh_all la trouve déjà à jour.
		_room_panel_sig = ""
		_refresh_room_panel(true)
	_refresh_all()
