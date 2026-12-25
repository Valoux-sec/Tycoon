extends "res://scripts/hud_popups.gd"
## Panneau de pièce du HUD : construction, rafraîchissement, modules à achat unique
## et actions d'achat / d'agrandissement.

# Une seule vue par fiche. Le raccourci Employés arrive directement sur l'équipe.
var _show_staff := false
var _room_switch: Button
var _module_marker: HudGlyph
var _activity_caption: Label
var _route_progress: ProgressBar

func _build_room_panel() -> void:
	_module_marker = HudGlyph.new("module_marker", C_GOLD, 32.0)
	_module_marker.name = "ModuleMarker"
	_module_marker.visible = false
	root.add_child(_module_marker)
	room_panel = PanelContainer.new()
	room_panel.name = "RoomPanel"
	room_panel.add_theme_stylebox_override("panel", _sb(C_PET_ROOM_BG, C_MGMT_BORDER, 1, 18, 12.0, true))
	room_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(room_panel)
	# Feuille basse au-dessus de la barre de navigation (NAV_TOP_OFFSET), hauteur de départ 520 px.
	_place(room_panel, Control.PRESET_BOTTOM_WIDE, 12, NAV_TOP_OFFSET - 520.0, -12, NAV_TOP_OFFSET)
	room_panel.visible = false
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 6)
	room_panel.add_child(vb)
	room_header = PanelContainer.new()
	room_header.name = "RoomHeader"
	room_header.add_theme_stylebox_override("panel", _sb(C_PET_ROOM_BG, C_MGMT_BORDER, 0, 10, 2.0))
	room_header.mouse_filter = Control.MOUSE_FILTER_STOP
	vb.add_child(room_header)
	var header_vb := VBoxContainer.new()
	header_vb.add_theme_constant_override("separation", 4)
	header_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room_header.add_child(header_vb)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_vb.add_child(header)
	room_icon = HudGlyph.new("room_default", C_PET_TEXT, 24.0)
	room_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(room_icon)
	room_title = _mk_bold_label("Pièce", 20, C_PET_TEXT)
	room_title.clip_text = true
	room_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header.add_child(room_title)
	room_count_chip = PanelContainer.new()
	room_count_chip.name = "RoomCountChip"
	room_count_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	room_count_chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room_count_chip.add_theme_stylebox_override("panel", _pet_pill(C_PET_NAVY, C_PET_DARK))
	header.add_child(room_count_chip)
	var cc_hb := HBoxContainer.new()
	cc_hb.add_theme_constant_override("separation", 5)
	cc_hb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	room_count_chip.add_child(cc_hb)
	room_count_glyph = HudGlyph.new("tab_contracts", C_PET_GOLD, 15.0)
	cc_hb.add_child(room_count_glyph)
	room_count_label = _mk_label("0 / 0", 13, C_PET_GOLD)
	cc_hb.add_child(room_count_label)
	_room_switch = Button.new()
	_room_switch.name = "RoomSwitch"
	_room_switch.custom_minimum_size = Vector2(114, 40)
	_style_button(_room_switch, C_NAVY_BTN, C_BAR_INCOME, C_MGMT_BORDER, 15)
	_room_switch.pressed.connect(_switch_room_view)
	header.add_child(_room_switch)
	header.add_child(_mk_close_button("RoomCloseButton", "Fermer le panneau", _close_room_panel))
	room_scroll = ScrollContainer.new()
	room_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	room_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	vb.add_child(room_scroll)
	room_body = VBoxContainer.new()
	room_body.add_theme_constant_override("separation", 6)
	room_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room_scroll.add_child(room_body)

func _switch_room_view() -> void:
	if not _room_switch.visible:
		return
	_clear_armed()
	_room_armed = ""
	_show_staff = not _show_staff
	_refresh_room_panel()
	_refresh_bottom_nav()

func _room_effective_selection(rid: String) -> String:
	## Module affiché dans la fiche : sélection courante, sinon prochain module à installer, sinon le premier.
	var defs := game.room_build_items(rid)
	if defs.is_empty():
		return ""
	if _room_selected_item != "" and not _room_item_def(defs, _room_selected_item).is_empty():
		return _room_selected_item
	var nxt := game.next_room_item(rid)
	if not nxt.is_empty():
		return str(nxt.get("id", ""))
	return str((defs[0] as Dictionary).get("id", ""))

func _room_panel_signature() -> String:
	## Résumé de l'état qui change l'affichage du panneau de modules (achats, sélection, fonds).
	if game == null or current_room_id == "":
		return ""
	var rid := current_room_id
	var room := game.room_def(rid)
	if room.is_empty():
		return ""
	if not game.unlocked_rooms.has(rid):
		var missing := maxf(0.0, float(room.get("cost", 0.0)) - game.money)
		var missing_sig := "" if missing <= 0.0 else game.fmt_money(missing)
		var req_sig := ""
		for raw_req in game.room_unlock_requirements(rid):
			var req: Dictionary = raw_req
			req_sig += "%s:%s," % [str(req.get("kind", "")), str(req.get("met", false))]
		return "%s|locked|%s|%s|%s" % [rid, str(game.can_unlock_room(rid)), missing_sig, req_sig]
	if _show_staff:
		return rid + "|" + _room_staff_signature(rid)
	if rid == "delivery_zone":
		return "%s|%d|%s" % [rid, game.delivery_level, game.can_upgrade_delivery()]
	var defs := game.room_build_items(rid)
	var owned := int(game.room_items.get(rid, {}).size())
	var nxt := game.next_room_item(rid)
	var sel_id := _room_effective_selection(rid)
	var sel_can_buy := false
	var owned_sig := ""
	for raw_item in defs:
		var item: Dictionary = raw_item
		var iid := str(item.get("id", ""))
		var has_it := game.is_room_item_purchased(rid, iid)
		owned_sig += "%s:%d," % [iid, 1 if has_it else 0]
		if iid == sel_id and not has_it:
			sel_can_buy = game.can_purchase_room_item(rid, iid)
	var can_buy := not nxt.is_empty() and game.money >= float(nxt.get("cost", 0.0))
	return "%s|unlocked|%d|%s|%s|buy:%s|owned:%s|sel:%s" % [rid, owned, str(nxt.get("id", "")), str(can_buy), str(sel_can_buy), owned_sig, sel_id]

func _room_staff_signature(rid: String) -> String:
	## Résumé stable du personnel de la pièce : effectifs, grades, salaires, statut, action
	## possible, motif de blocage et action armée.
	var sig := "armed:" + confirm_key
	for raw_row in game.get_room_staff_rows(rid):
		var row: Dictionary = raw_row
		var key := str(row.get("key", ""))
		if key == "":
			continue
		sig += ";%s|%s|%s|%s|%s|%s" % [key, str(row.get("title", "")), str(row.get("subtitle", "")), str(row.get("state", "")), str(row.get("status", "")), str(row.get("can_act", ""))]
		if not bool(row.get("can_act", false)):
			sig += "|" + str(row.get("reason", ""))
	return sig

func _validate_staff_armed(rid: String) -> void:
	## Confirmation d'employé armée dans la fiche : valide tant que sa ligne existe et
	## reste réalisable (employé encore présent, fonds suffisants pour la promotion).
	if confirm_key == "" or _room_armed != "":
		return
	var still_valid := false
	for raw_row in game.get_room_staff_rows(rid):
		var row: Dictionary = raw_row
		if str(row.get("secondary_key", "")) == confirm_key:
			still_valid = true
			break
		if str(row.get("key", "")) == confirm_key:
			still_valid = bool(row.get("can_act", false)) and str(row.get("state", "action")) != "locked"
			break
	if not still_valid:
		_clear_armed()

func _validate_room_armed(rid: String) -> void:
	## Une action armée reste armée tant qu'elle vise cette pièce et reste possible.
	if _room_armed == "":
		return
	if _room_armed.begins_with("unlock:"):
		var target := _room_armed.substr(7)
		if target != rid or not game.can_unlock_room(target):
			_room_armed = ""
	elif _room_armed.begins_with("buy:"):
		var target := _room_armed.substr(4)
		if target != rid or not game.can_purchase_room_item(target, _room_effective_selection(target)):
			_room_armed = ""
	else:
		_room_armed = ""

func _update_module_marker() -> void:
	# Le repère reste lisible même si un établi cache le fantôme de la chaise.
	var point := world.module_preview_screen_position()
	_module_marker.visible = point.is_finite() and point.y > ShopWorld.TOP_BAR_INSET_PX + 40.0 and point.y < room_panel.position.y
	if _module_marker.visible:
		_module_marker.position = (point - Vector2(16.0, 38.0)).round()

func _sync_module_preview(rid: String, unlocked: bool) -> void:
	## Fantôme d'aperçu : le module non installé sélectionné dans la fiche pièce s'affiche en
	## transparence dans la pièce (avant achat) ; un module installé n'a pas de fantôme.
	if world == null:
		return
	if not unlocked or _show_staff:
		world.clear_module_preview()
		return
	world.set_module_preview(rid, _room_effective_selection(rid))

func _refresh_room_panel(keep_scroll: bool = false) -> void:
	if game == null or room_body == null:
		return
	var room := game.room_def(current_room_id)
	if room.is_empty():
		_close_room_panel()
		return
	var rid := current_room_id
	_validate_room_armed(rid)
	_room_switch.visible = game.unlocked_rooms.has(rid) and rid in ["reception", "main_workshop"]
	_show_staff = _show_staff and _room_switch.visible
	_room_switch.text = "Modules" if _show_staff else "Personnel"
	if _show_staff:
		_validate_staff_armed(rid)
	var sv := room_scroll.scroll_vertical if (keep_scroll and room_scroll != null) else 0
	var focus_key := _room_focus_key() if keep_scroll else ""
	_room_panel_sig = _room_panel_signature()
	var unlocked: bool = game.unlocked_rooms.has(rid)
	if room_icon != null:
		room_icon.kind = GameContent.room_icon_key(rid) if unlocked else "tab_tools"
		room_icon.queue_redraw()
	room_title.text = str(room.get("name", "Pièce")) + (" · Équipe" if _show_staff else "")
	var max_items := game.get_room_max_progress(rid)
	var owned_n := game.get_room_progress(rid)
	if room_count_chip != null:
		room_count_chip.visible = unlocked and not _show_staff and (max_items > 0 or rid == "delivery_zone")
		if unlocked:
			room_count_label.text = "Niv. %d / %d" % [game.delivery_level + 1, GameContent.DELIVERY_TIERS.size()] if rid == "delivery_zone" else "%d / %d" % [owned_n, max_items]
			room_count_glyph.visible = rid != "delivery_zone"
			room_count_glyph.kind = "check"
			room_count_glyph.color = C_PET_GOLD
			room_count_label.add_theme_color_override("font_color", C_PET_GOLD)
		room_count_glyph.queue_redraw()
	room_tabs.clear()
	room_buy_button = null
	room_detail_card = null
	_activity_caption = null
	_route_progress = null
	_clear_children(room_body)
	if not unlocked:
		_build_locked_room_content(room)
	elif _show_staff:
		_build_room_staff_block(rid)
	else:
		_build_unlocked_room_content(room)
	_sync_module_preview(rid, unlocked)
	if room_scroll != null:
		room_scroll.set_deferred("scroll_vertical", sv if keep_scroll else 0)
	if focus_key != "":
		_restore_room_focus.call_deferred(focus_key)
	_room_fit_token += 1
	_fit_room_panel_to_content.call_deferred(_room_fit_token)

func _room_focus_key() -> String:
	## Décrit le bouton focalisé dans la fiche (« Row_<clé>|Bouton ») pour le restaurer après
	## reconstruction (armement puis confirmation d'un employé au clavier).
	if not is_inside_tree() or room_body == null:
		return ""
	var n: Node = get_viewport().gui_get_focus_owner()
	if n == null or not room_body.is_ancestor_of(n):
		return ""
	var btn_name := str(n.name) if n is Button else ""
	if btn_name.begins_with("RoomTab_") or btn_name in ["RoomBuyButton", "RoomUnlockButton"]:
		return btn_name
	var row_name := ""
	var p: Node = n.get_parent()
	while p != null and p != room_body:
		if str(p.name).begins_with("Row_"):
			row_name = str(p.name)
			break
		p = p.get_parent()
	if row_name == "":
		return ""
	return row_name + "|" + btn_name

func _restore_room_focus(key: String) -> void:
	if room_body == null or not room_panel.visible:
		return
	var parts := key.split("|")
	var row := room_body.find_child(parts[0], true, false)
	if row == null:
		return
	if row is Button and not row.disabled:
		row.grab_focus()
		return
	var target: Button = null
	if parts.size() > 1 and parts[1] != "":
		var same := row.find_child(parts[1], true, false) as Button
		if same != null and same.is_visible_in_tree() and not same.disabled:
			target = same
	if target == null:
		for btn_raw in row.find_children("*", "Button", true, false):
			var b := btn_raw as Button
			if b != null and b.is_visible_in_tree() and not b.disabled:
				target = b
				break
	if target != null:
		target.grab_focus()

func _fit_room_panel_to_content(token: int) -> void:
	## Ajuste la hauteur de la feuille basse au contenu (onglets + fiche), sans grand vide bleu.
	## Attend deux images : la largeur réelle de la grille et des textes doit être calculée.
	if not is_inside_tree():
		return
	await get_tree().process_frame
	await get_tree().process_frame
	if token != _room_fit_token or room_panel == null or not room_panel.visible or room_header == null or room_body == null:
		return
	var body_h := maxf(room_body.size.y, room_body.get_combined_minimum_size().y)
	var head_h := maxf(room_header.size.y, room_header.get_combined_minimum_size().y)
	# Feuille basse compacte façon PET : au-delà de 580 px (panneau CONSTRUIRE avec grand aperçu), le contenu défile.
	var panel_h := clampf(body_h + head_h + 38.0, 116.0, 580.0)
	room_panel.offset_left = 12.0
	room_panel.offset_right = -12.0
	room_panel.offset_bottom = NAV_TOP_OFFSET
	room_panel.offset_top = NAV_TOP_OFFSET - panel_h
	if world != null and current_room_id != "" and world._is_portrait_layout() and world._focus_room_id == current_room_id:
		# La feuille est remontée au-dessus de la barre basse : l'inclinaison suit son bord haut.
		world.set_panel_inset(0.0, -room_panel.offset_top + safe_insets.w)

func _room_benefit_style(kind: String, rid: String) -> Array:
	match kind:
		"speed":
			return ["bolt", C_PET_TEXT]
		"quality":
			return ["check", C_PET_TEXT]
		"instant_rep":
			return ["star", C_PET_GOLD]
		"satisfaction":
			return ["cross", C_PET_RED_VIF]
		"seats":
			return ["people", C_PET_TEXT]
		"patience", "reception_speed":
			return ["clock", C_PET_TEXT]
		"contract_money":
			return ["coin", C_PET_GOLD]
		"xp":
			return ["level", C_PET_GOLD]
		"slots":
			return ["tab_workbenches", C_PET_TEXT]
	return [GameContent.room_icon_key(rid), C_PET_TEXT]

func _room_requirement_style(req: Dictionary) -> Array:
	match str(req.get("kind", "")):
		"rep":
			return ["star", C_PET_GOLD]
		"player_level":
			return ["level", C_PET_GOLD]
		"shop":
			return ["tab_shop", C_PET_TEXT]
		"room":
			return [GameContent.room_icon_key(str(req.get("room_id", ""))), C_PET_TEXT]
	return ["check", C_PET_TEXT]

func _build_locked_room_content(room: Dictionary) -> void:
	var rid := current_room_id
	var issues := game.room_unlock_issues(rid)
	var desc_lbl := _mk_label(str(room.get("description", "")), 14, C_PET_SUBTEXT, true)
	desc_lbl.name = "RoomLockedDesc"
	desc_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	room_body.add_child(desc_lbl)
	# 3. Aperçu 3D de la pièce sur fond quadrillé bleu.
	var preview := RoomPreviewCanvas.new()
	preview.name = "RoomLockedPreview"
	var preview_path := "res://assets/ui/room_previews/%s.png" % rid
	if ResourceLoader.exists(preview_path):
		preview.texture = load(preview_path)
	room_body.add_child(preview)
	# 4. Bande sombre « AMÉLIORER : » avec les avantages de la pièce.
	var benefit_strip := PanelContainer.new()
	benefit_strip.name = "RoomLockedBenefits"
	var strip_sb := _sb(C_PET_DARK, Color(0.12, 0.22, 0.36), 1, 8, 0.0, false)
	strip_sb.content_margin_left = 9.0
	strip_sb.content_margin_right = 9.0
	strip_sb.content_margin_top = 5.0
	strip_sb.content_margin_bottom = 5.0
	benefit_strip.add_theme_stylebox_override("panel", strip_sb)
	room_body.add_child(benefit_strip)
	var bhb := HBoxContainer.new()
	bhb.add_theme_constant_override("separation", 7)
	benefit_strip.add_child(bhb)
	for raw_tag in game.room_benefit_tags(rid):
		var tag: Dictionary = raw_tag
		var style := _room_benefit_style(str(tag.get("kind", "")), rid)
		bhb.add_child(HudGlyph.new(str(style[0]), style[1], 14.0))
		bhb.add_child(_mk_label(str(tag.get("label", "")), 12, C_PET_TEXT))
	# 5. Bande sombre « REQUIERT : » avec les prérequis (icônes + valeurs).
	var req_strip := PanelContainer.new()
	req_strip.name = "RoomLockedRequirements"
	req_strip.add_theme_stylebox_override("panel", strip_sb)
	room_body.add_child(req_strip)
	var rhf := HFlowContainer.new()
	rhf.add_theme_constant_override("h_separation", 10)
	rhf.add_theme_constant_override("v_separation", 2)
	req_strip.add_child(rhf)
	rhf.add_child(_mk_label("Prérequis", 13, C_MUTED))
	for raw_req in game.room_unlock_requirements(rid):
		var req: Dictionary = raw_req
		var rstyle := _room_requirement_style(req)
		var item_box := HBoxContainer.new()
		item_box.add_theme_constant_override("separation", 3)
		var tip := ""
		match str(req.get("kind", "")):
			"rep":
				tip = "Réputation requise : %s" % str(req.get("text", ""))
			"player_level":
				tip = "Niveau de joueur requis : %d" % int(req.get("value", 0.0))
			"shop":
				tip = "Boutique requise : %s" % str(req.get("name", ""))
			"room":
				var req_equip := int(req.get("level", 0.0))
				tip = "Pièce préalable : %s (%d équipements installés requis)" % [str(req.get("name", "")), req_equip] if req_equip > 0 else "Pièce préalable : %s" % str(req.get("name", ""))
		item_box.tooltip_text = tip
		item_box.add_child(HudGlyph.new(str(rstyle[0]), rstyle[1], 15.0))
		var val_col := C_PET_TEXT if bool(req.get("met", true)) else Color(1.0, 0.56, 0.56)
		var val_lbl := _mk_label(str(req.get("text", "")), 12, val_col)
		val_lbl.tooltip_text = tip
		item_box.add_child(val_lbl)
		rhf.add_child(item_box)
	# 6. Gros bouton vert chiffré « CONSTRUIRE », centré comme sur la capture PET.
	var can_unlock := game.can_unlock_room(rid)
	var unlock_armed := _room_armed == ("unlock:" + rid)
	var cost := float(room.get("cost", 0.0))
	var action_txt := "CONFIRMER" if unlock_armed else "CONSTRUIRE"
	var price_txt := game.fmt_money(cost) if cost > 0.0 else ""
	var btn_kind := "normal"
	if unlock_armed:
		btn_kind = "armed"
	elif not can_unlock:
		btn_kind = "disabled"
	var unlock_btn := _big_pet_button("RoomUnlockButton", action_txt, price_txt, btn_kind, Vector2(176, 56))
	unlock_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	unlock_btn.disabled = not can_unlock
	var unlock_tip := "Construire cette pièce"
	if not issues.is_empty():
		unlock_tip = str(issues[0])
		# La réputation monte par petits pas : afficher le seuil fixe évite une valeur périmée.
		if unlock_tip.begins_with("Réputation "):
			unlock_tip = "Réputation requise : %s." % game.fmt_num(float(room.get("rep", 0.0)), 0)
	unlock_btn.tooltip_text = unlock_tip
	unlock_btn.pressed.connect(_on_unlock_pressed.bind(rid))
	room_body.add_child(unlock_btn)
	if unlock_armed:
		var hint := _mk_label("Cliquez à nouveau pour confirmer.", 12, C_PET_GOLD, true)
		hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		room_body.add_child(hint)

func _big_pet_button(node_name: String, action_text: String, price_text: String, kind: String = "normal", min_size: Vector2 = Vector2(132, 62)) -> Button:
	## Gros bouton vert chiffré style PET (CONSTRUIRE / AMÉLIORER / RECRUTER), or quand armé.
	var btn := Button.new()
	btn.name = node_name
	btn.custom_minimum_size = min_size
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if min_size.x <= 0.0 else Control.SIZE_SHRINK_END
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	btn.focus_mode = Control.FOCUS_ALL
	var fg := _pet_button_fg(kind)
	_style_pet_button(btn, kind, 10.0, 6.0)
	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_theme_constant_override("separation", 1)
	vb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vb.offset_bottom = -5.0
	btn.add_child(vb)
	var action_lbl := _mk_bold_label(action_text, 13, fg)
	action_lbl.name = "ActionLabel"
	action_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(action_lbl)
	if price_text != "":
		var prow := HBoxContainer.new()
		prow.alignment = BoxContainer.ALIGNMENT_CENTER
		prow.add_theme_constant_override("separation", 4)
		prow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(prow)
		if kind == "owned":
			prow.add_child(HudGlyph.new("check", fg, 13.0))
		else:
			prow.add_child(_pet_icon_rect("coin", C_PET_GOLD if kind != "disabled" else fg, 13.0))
		var price_lbl := _mk_label(price_text, 12, fg)
		price_lbl.name = "PriceLabel"
		price_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		prow.add_child(price_lbl)
	return btn

func _room_item_def(defs: Array, item_id: String) -> Dictionary:
	for d in defs:
		if str(d.get("id", "")) == item_id:
			return d
	return {}

func _room_item_glyph(kind: String) -> String:
	match kind:
		"bench":
			return "tab_workbenches"
		"chair":
			return "chair"
		"cabinet":
			return "cabinet"
		"monitor":
			return "monitor"
		"machine":
			return "machine"
		"shelf":
			return "shelf"
		"plant":
			return "plant"
		"table":
			return "table"
		"box":
			return "box"
		"counter":
			return "counter"
		"light":
			return "light"
	return "tab_tools"

func _style_room_tab(btn: Button, selected: bool, owned: bool) -> void:
	# Références PET 07/08/09 : onglet sélectionné cyan pâle, installé bleu vif, verrouillé bleu nuit.
	var bg := C_PET_TAB_SELECTED if selected else (C_PET_TAB_OWNED if owned else C_PET_TAB_LOCKED)
	var border := Color(0.95, 0.99, 1.0) if selected else (Color(0.62, 0.81, 1.0) if owned else Color(0.16, 0.27, 0.44))
	var bw := 1 if selected else 0
	btn.add_theme_stylebox_override("focus", _btn_sb(Color.TRANSPARENT, C_GOLD, true, 4.0, 4.0, 12))
	for state in ["normal", "hover", "pressed"]:
		var col := bg
		if state == "hover":
			col = bg.lightened(0.08)
		elif state == "pressed":
			col = bg.darkened(0.10)
		var sb := _btn_sb(col, border, true, 4.0, 4.0, 12)
		sb.set_border_width_all(bw)
		btn.add_theme_stylebox_override(state, sb)

func _on_room_tab_selected(item_id: String) -> void:
	if game == null or current_room_id == "":
		return
	_room_armed = ""
	if confirm_key != "":
		# Une confirmation de personnel en attente est annulée quand on change de module.
		_clear_armed()
	_room_selected_item = item_id
	_refresh_room_panel(true)
	room_scroll.set_deferred("scroll_vertical", 0)

func _build_unlocked_room_content(room: Dictionary) -> void:
	## Interface de modules façon PET : fiche de l'objet sélectionné (icône, nom, description,
	## bouton d'achat, bande d'effets à icônes) et rangée de modules.
	var rid := current_room_id
	var defs := game.room_build_items(rid)
	var owned: Dictionary = game.room_items.get(rid, {})
	if rid == "delivery_zone":
		_build_delivery_panel()
		return
	if defs.is_empty():
		for benefit in game.room_benefit_tags(rid):
			room_body.add_child(_mk_label(str(benefit.label), 16, C_BAR_INCOME, true))
		return
	_room_selected_item = _room_effective_selection(rid)
	var sel := _room_item_def(defs, _room_selected_item)
	_build_room_module_card(rid, sel)
	_build_room_module_row(rid, defs, owned)

func _build_delivery_panel() -> void:
	var row := HBoxContainer.new()
	room_body.add_child(row)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(info)
	var revenue := game.fmt_money(TycoonEconomy.delivery_income(game.delivery_level))
	info.add_child(_mk_bold_label("%s par camion" % revenue, 21, C_BAR_INCOME))
	_activity_caption = _mk_label("", 15, C_PET_SUBTEXT)
	info.add_child(_activity_caption)
	if game.delivery_next_cost() > 0.0:
		var next := game.fmt_money(TycoonEconomy.delivery_income(game.delivery_level + 1))
		var enabled := game.can_upgrade_delivery()
		room_buy_button = _big_pet_button("DeliveryUpgrade", "PASSER À %s" % next, game.fmt_money(game.delivery_next_cost()), "normal" if enabled else "disabled", Vector2(158, 58))
		room_buy_button.disabled = not enabled
		room_buy_button.pressed.connect(_upgrade_delivery)
		row.add_child(room_buy_button)
	else:
		row.add_child(_mk_label("Niveau max.", 15, C_PET_SUBTEXT))
	_route_progress = _mk_bar(C_BAR_INCOME, 5)
	_route_progress.max_value = TycoonEconomy.DELIVERY_INTERVAL
	room_body.add_child(_route_progress)
	_update_room_activity()

func _update_room_activity() -> void:
	if _route_progress == null or current_room_id != "delivery_zone":
		return
	_route_progress.value = game.delivery_elapsed
	_activity_caption.text = "Prochain camion dans %s" % game.fmt_duration(TycoonEconomy.DELIVERY_INTERVAL - game.delivery_elapsed)

func _upgrade_delivery() -> void:
	if current_room_id == "delivery_zone" and game.upgrade_delivery():
		game.save_after_action()
		_refresh_all()

func _build_room_staff_block(rid: String) -> void:
	## Personnel de la pièce, au même endroit que les modules : l'embauche, la promotion et
	## le licenciement se font ici, dans la fiche de la pièce où travaillent les employés.
	var staff_rows: Array = game.get_room_staff_rows(rid)
	if staff_rows.is_empty():
		return
	var staff_box := VBoxContainer.new()
	staff_box.name = "RoomStaffBox"
	staff_box.add_theme_constant_override("separation", 5)
	room_body.add_child(staff_box)
	_build_rows_into(staff_box, staff_rows, true, true)

func _room_stat_style(kind: String) -> Array:
	## Icône et couleur des pastilles d'effet de la bande sombre (façon stats PET).
	match kind:
		"speed":
			return ["bolt", C_PET_GOLD]
		"quality":
			return ["gear", Color(0.55, 0.82, 1.0)]
		"instant_rep":
			return ["star", C_PET_GOLD]
		"satisfaction":
			return ["cross", C_PET_RED_VIF]
		"seats":
			return ["people", C_PET_TEXT]
		"patience":
			return ["clock", C_PET_TEXT]
		"reception_speed":
			return ["clock", C_PET_BLUE_SOFT]
		"contract_money":
			return ["coin", C_PET_GREEN_LIGHT]
		"xp":
			return ["level", C_PET_GOLD]
	return ["check", C_PET_TEXT]

func _room_item_effect_chips(rid: String, item: Dictionary) -> Array:
	## Pastilles de la bande d'effets : {kind, icon, color, text}, depuis les effets structurés de game.gd.
	var out: Array = []
	for raw in game.room_item_effects(rid, str(item.get("id", ""))):
		var eff: Dictionary = raw
		var kind := str(eff.get("kind", "effect"))
		var style := _room_stat_style(kind)
		var icon := _room_item_glyph(str(item.get("type", ""))) if kind == "effect" else str(style[0])
		out.append({"kind": kind, "icon": icon, "color": style[1], "text": str(eff.get("full", ""))})
	return out

func _build_room_module_card(rid: String, sel: Dictionary) -> void:
	var sel_id := str(sel.get("id", ""))
	var sel_owned := game.is_room_item_purchased(rid, sel_id)
	var base_cost := float(sel.get("cost", 0.0))
	var arm_key := "buy:" + rid
	var armed := _room_armed == arm_key
	var action_txt := "CONSTRUIRE"
	var price_txt := game.fmt_money(base_cost)
	var btn_kind := "normal"
	var can_press := false
	var tip := ""
	if sel_owned:
		action_txt = "INSTALLÉ"
		price_txt = ""
		btn_kind = "owned"
		tip = "Module installé (achat unique)."
	elif armed:
		action_txt = "CONFIRMER"
		btn_kind = "armed"
		can_press = true
		tip = "Cliquez à nouveau pour confirmer"
	elif game.money < base_cost:
		action_txt = "CONSTRUIRE"
		btn_kind = "disabled"
		tip = "Fonds insuffisants (%s requis)." % game.fmt_money(base_cost)
	else:
		action_txt = "CONSTRUIRE"
		can_press = true
		tip = "Construire ce module"
	# Carte de l'objet sélectionné, comme la carte « BARRES À TRACTION » de PET.
	room_detail_card = PanelContainer.new()
	room_detail_card.name = "RoomDetailCard"
	room_detail_card.add_theme_stylebox_override("panel", _sb(C_MGMT_BG, C_MGMT_BORDER, 0, 12, 9.0, false))
	room_body.add_child(room_detail_card)
	var dvb := VBoxContainer.new()
	dvb.add_theme_constant_override("separation", 6)
	room_detail_card.add_child(dvb)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 9)
	dvb.add_child(top)
	var info := VBoxContainer.new()
	info.add_theme_constant_override("separation", 3)
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(info)
	var item_name := _mk_bold_label(str(sel.get("name", "")), 18, C_PET_TEXT, true)
	item_name.name = "ItemName"
	info.add_child(item_name)
	var desc_lbl := _mk_label(str(sel.get("desc", "")), 14, C_PET_SUBTEXT, true)
	desc_lbl.name = "ItemDesc"
	info.add_child(desc_lbl)
	var buy_btn := _big_pet_button("RoomBuyButton", action_txt, price_txt, btn_kind, Vector2(146, 64))
	room_buy_button = buy_btn
	buy_btn.disabled = not can_press
	buy_btn.tooltip_text = tip
	var buy_action := buy_btn.find_child("ActionLabel", true, false) as Label
	if buy_action != null:
		buy_action.add_theme_font_size_override("font_size", 15)
	var buy_price := buy_btn.find_child("PriceLabel", true, false) as Label
	if buy_price != null:
		buy_price.add_theme_font_size_override("font_size", 13)
	if can_press:
		buy_btn.pressed.connect(_on_buy_item_pressed.bind(rid, sel_id))
	top.add_child(buy_btn)
	_build_room_module_strip(dvb, rid, sel)
	if armed:
		var arm_txt := "Cliquez à nouveau sur CONFIRMER pour installer ce module (%s)." % game.fmt_money(base_cost)
		room_body.add_child(_mk_label(arm_txt, 12, C_PET_GOLD, true))

func _build_room_module_strip(parent: VBoxContainer, rid: String, sel: Dictionary) -> void:
	## Bande d'effets d'un module (achat unique) : une pastille par effet.
	var item_id := str(sel.get("id", ""))
	var strip := PanelContainer.new()
	strip.name = "RoomModuleStrip"
	var strip_sb := _sb(C_PET_DARK, Color(0.12, 0.22, 0.36), 1, 9, 0.0, false)
	strip_sb.content_margin_left = 10.0
	strip_sb.content_margin_right = 10.0
	strip_sb.content_margin_top = 6.0
	strip_sb.content_margin_bottom = 6.0
	strip.add_theme_stylebox_override("panel", strip_sb)
	parent.add_child(strip)
	var shb := HFlowContainer.new()
	shb.name = "RoomModuleStripRow"
	shb.add_theme_constant_override("h_separation", 16)
	strip.add_child(shb)
	var cur: Array = _room_item_effect_chips(rid, sel)
	var whole_cur := ""
	for i in cur.size():
		var chip_data: Dictionary = cur[i]
		whole_cur += ("" if i == 0 else " · ") + str(chip_data.get("text", ""))
		var chip := HBoxContainer.new()
		chip.name = "RoomStatChip_%s" % str(chip_data.get("kind", "effect"))
		chip.add_theme_constant_override("separation", 4)
		chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		shb.add_child(chip)
		chip.add_child(HudGlyph.new(str(chip_data.get("icon", "check")), chip_data.get("color", C_PET_TEXT), 15.0))
		var cur_lbl := _mk_bold_label(str(chip_data.get("text", "")), 13, C_PET_TEXT)
		cur_lbl.name = "RoomModuleEffect" if i == 0 else "RoomModuleStat"
		chip.add_child(cur_lbl)
	shb.tooltip_text = whole_cur

func _build_room_module_row(rid: String, defs: Array, owned: Dictionary) -> void:
	## Une rangée de prix ou d'états, sur toute la largeur de la fiche.
	var grid := GridContainer.new()
	grid.name = "RoomTabsGrid"
	grid.columns = defs.size()
	grid.add_theme_constant_override("h_separation", 5)
	grid.add_theme_constant_override("v_separation", 5)
	grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room_body.add_child(grid)
	for raw_item in defs:
		var item: Dictionary = raw_item
		var item_id := str(item.get("id", ""))
		var has_it: bool = owned.has(item_id)
		var selected := item_id == _room_selected_item
		var tab := Button.new()
		tab.name = "RoomTab_" + item_id
		tab.custom_minimum_size = Vector2(0, 76)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tab.size_flags_vertical = Control.SIZE_EXPAND_FILL
		tab.focus_mode = Control.FOCUS_ALL
		var eff_parts: Array = []
		for raw_eff in game.room_item_effects(rid, item_id):
			eff_parts.append(str((raw_eff as Dictionary).get("full", "")))
		tab.tooltip_text = "%s — %s" % [str(item.get("name", "")), " · ".join(eff_parts)]
		_style_room_tab(tab, selected, has_it)
		tab.pressed.connect(_on_room_tab_selected.bind(item_id))
		grid.add_child(tab)
		var icon_center := CenterContainer.new()
		icon_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		tab.add_child(icon_center)
		icon_center.offset_bottom = -22.0
		var glyph_col := C_PET_TILE_ICON if selected else (C_BAR_INCOME if has_it else C_MUTED)
		icon_center.add_child(HudGlyph.new(_room_item_glyph(str(item.get("type", ""))), glyph_col, 34.0))
		var caption := "Installé" if has_it else game.fmt_money(float(item.get("cost", 0.0)))
		var price := _mk_bold_label(caption, 13, C_PET_DARK if selected else (C_BAR_INCOME if has_it else C_PET_TEXT))
		price.name = "TilePrice"
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		price.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
		price.offset_top = -27.0
		tab.add_child(price)
		room_tabs[item_id] = tab

func _on_unlock_pressed(room_id: String) -> void:
	if game == null:
		return
	var key := "unlock:" + room_id
	if _room_armed != key:
		if confirm_key != "":
			_clear_armed()
		_room_armed = key
		_refresh_room_panel(true)
		return
	_room_armed = ""
	if game.unlock_room(room_id):
		_room_selected_item = ""
		game.save_after_action()
		_refresh_all()
		# L'événement room_updated a pu construire la fiche avant la remise à zéro :
		# on la reconstruit pour que la sélection soit le premier module à installer.
		_refresh_room_panel()
	else:
		_refresh_room_panel()

func _on_buy_item_pressed(room_id: String, item_id: String = "") -> void:
	if game == null:
		return
	if item_id == "" and game.next_room_item(room_id).is_empty():
		return
	var key := "buy:" + room_id
	if _room_armed != key:
		if confirm_key != "":
			_clear_armed()
		_room_armed = key
		_refresh_room_panel(true)
		return
	_room_armed = ""
	if game.purchase_room_item(room_id, item_id):
		_room_selected_item = ""
		game.save_after_action()
		_refresh_all()
		# L'événement room_updated a pu rafraîchir le panneau avant la remise à zéro de
		# la sélection : on réaffiche la fiche sur le module suivant.
		_refresh_room_panel(true)
	else:
		_refresh_room_panel(true)

func _close_room_panel() -> void:
	if _module_marker != null:
		_module_marker.visible = false
	var was_open: bool = current_room_id != "" or (room_panel != null and room_panel.visible)
	if room_panel != null:
		room_panel.visible = false
	current_room_id = ""
	_room_panel_sig = ""
	_room_armed = ""
	if confirm_key != "":
		_clear_armed()
	_room_selected_item = ""
	room_tabs.clear()
	room_buy_button = null
	if world != null:
		# Fin de l'inspection : le fantôme du module sélectionné disparaît aussi.
		world.clear_module_preview()
	if was_open and world != null:
		# Fin de l'inspection : on revient à la vue d'ensemble de l'atelier.
		world.set_panel_inset(0.0)
		world.reset_camera()
	_refresh_bottom_nav()
