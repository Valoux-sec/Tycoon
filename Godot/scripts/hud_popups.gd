extends "res://scripts/hud_style.gd"
## Popups modaux du HUD : cadeau quotidien, retour hors ligne et gestion du focus modal.
## S'appuie sur les rappels virtuels de hud_style.gd (fermeture du panneau, aide, etc.).

func _build_modals() -> void:
	_build_daily_popup()
	_build_offline_popup()
	_build_save_warning_popup()
	_build_quit_save_popup()

func _make_modal_overlay(node_name: String, dim_alpha: float) -> Control:
	var overlay := Control.new()
	overlay.name = node_name
	overlay.visible = false
	overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.035, 0.075, dim_alpha)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	overlay.add_child(dim)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return overlay

func _build_daily_popup() -> void:
	daily_popup = _make_modal_overlay("DailyPopup", 0.68)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	daily_popup.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(680, 0)
	panel.add_theme_stylebox_override("panel", _sb(Color(0.065, 0.11, 0.195, 0.99), C_GOLD.darkened(0.12), 3, 22, 18.0, true))
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	vb.add_child(head)
	var ttl := _mk_label("CADEAU DU JOUR", 24, C_GOLD)
	ttl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(ttl)
	var sub := _mk_label("Revenez chaque jour : les récompenses grandissent !", 13, C_MUTED, true)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	sub.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	head.add_child(sub)
	var close_b := Button.new()
	close_b.text = "X"
	close_b.custom_minimum_size = Vector2(34, 34)
	close_b.tooltip_text = "Fermer (Échap)"
	close_b.pressed.connect(_close_daily_popup)
	_style_button(close_b, C_GHOST, C_MUTED, C_BORDER, 13, 8, 2)
	head.add_child(close_b)
	vb.add_child(_hsep())
	daily_tiles_box = GridContainer.new()
	daily_tiles_box.columns = 4
	daily_tiles_box.add_theme_constant_override("h_separation", 8)
	daily_tiles_box.add_theme_constant_override("v_separation", 8)
	daily_tiles_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vb.add_child(daily_tiles_box)
	vb.add_child(_hsep())
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	footer.alignment = BoxContainer.ALIGNMENT_CENTER
	vb.add_child(footer)
	daily_streak_label = _mk_label("", 13, C_CYAN_SOFT, true)
	daily_streak_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	daily_streak_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	footer.add_child(daily_streak_label)
	daily_claim_button = Button.new()
	daily_claim_button.custom_minimum_size = Vector2(230, 44)
	daily_claim_button.tooltip_text = "Récupérer le cadeau du jour"
	daily_claim_button.pressed.connect(_on_daily_claim_pressed)
	footer.add_child(daily_claim_button)

func _build_offline_popup() -> void:
	offline_popup = _make_modal_overlay("OfflinePopup", 0.72)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	offline_popup.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(580, 0)
	panel.add_theme_stylebox_override("panel", _sb(Color(0.065, 0.11, 0.195, 0.99), C_CYAN.darkened(0.05), 3, 22, 18.0, true))
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 8)
	vb.add_child(head)
	head.add_child(HudGlyph.new("gift", C_GOLD, 24.0))
	head.add_child(_mk_label("BON RETOUR !", 24, C_GOLD))
	var sub := _mk_label("Votre atelier a continué de travailler pendant votre absence.", 13, C_MUTED, true)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(sub)
	vb.add_child(_hsep())
	offline_body = VBoxContainer.new()
	offline_body.add_theme_constant_override("separation", 8)
	vb.add_child(offline_body)
	var note := _mk_label("Récompenses déjà créditées sur votre compte", 11, C_MUTED)
	note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(note)
	var btn_center := CenterContainer.new()
	vb.add_child(btn_center)
	offline_dismiss_button = Button.new()
	offline_dismiss_button.custom_minimum_size = Vector2(250, 46)
	offline_dismiss_button.text = "FERMER"
	offline_dismiss_button.tooltip_text = "Fermer le rapport de retour"
	offline_dismiss_button.pressed.connect(_on_offline_dismiss_pressed)
	_style_button(offline_dismiss_button, C_BLUE, C_WHITE, C_BORDER_BLUE, 15, 12, 10)
	btn_center.add_child(offline_dismiss_button)

func _build_save_warning_popup() -> void:
	## Modale de protection d'une sauvegarde illisible : aucun écrasement sans choix explicite.
	save_warning_popup = _make_modal_overlay("SaveWarningPopup", 0.80)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	save_warning_popup.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620, 0)
	panel.add_theme_stylebox_override("panel", _sb(Color(0.11, 0.075, 0.065, 0.99), C_DANGER.darkened(0.10), 3, 22, 18.0, true))
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 10)
	vb.add_child(head)
	head.add_child(HudGlyph.new("warning", C_DANGER, 28.0))
	head.add_child(_mk_label("SAUVEGARDE ILLISIBLE", 22, C_WHITE_WARM))
	vb.add_child(_hsep())
	save_warning_body = _mk_label("", 14, C_TEXT, true)
	save_warning_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(save_warning_body)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 10)
	vb.add_child(buttons)
	save_warning_close_button = Button.new()
	save_warning_close_button.name = "SaveWarningCloseButton"
	save_warning_close_button.text = "JOUER SANS SAUVEGARDER"
	save_warning_close_button.custom_minimum_size = Vector2(190, 44)
	save_warning_close_button.tooltip_text = "Fermer l'avertissement sans rien écraser"
	save_warning_close_button.pressed.connect(_on_save_warning_close_pressed)
	_style_button(save_warning_close_button, C_NAVY_BTN, C_TEXT, C_BTN_BORDER, 13, 10, 8)
	buttons.add_child(save_warning_close_button)
	save_warning_backup_button = Button.new()
	save_warning_backup_button.name = "SaveWarningBackupButton"
	save_warning_backup_button.text = "UTILISER LA COPIE DE SECOURS"
	save_warning_backup_button.custom_minimum_size = Vector2(240, 44)
	save_warning_backup_button.tooltip_text = "Enregistrer la copie de secours chargée (l'ancien fichier reste conservé)"
	save_warning_backup_button.pressed.connect(_on_save_backup_accept_pressed)
	_style_button(save_warning_backup_button, C_PET_GREEN, C_PET_DARK, Color(0.66, 0.95, 0.62), 13, 10, 8)
	buttons.add_child(save_warning_backup_button)
	save_warning_new_game_button = Button.new()
	save_warning_new_game_button.name = "SaveWarningNewGameButton"
	save_warning_new_game_button.text = "EFFACER ET RECOMMENCER"
	save_warning_new_game_button.custom_minimum_size = Vector2(220, 44)
	save_warning_new_game_button.tooltip_text = "Effacer la sauvegarde illisible et démarrer une nouvelle partie"
	save_warning_new_game_button.pressed.connect(_on_save_new_game_pressed)
	_style_button(save_warning_new_game_button, Color(0.62, 0.11, 0.12), C_PET_TEXT, Color(1.0, 0.45, 0.47), 13, 10, 8)
	buttons.add_child(save_warning_new_game_button)

func _build_quit_save_popup() -> void:
	## Modale de fermeture : l'écriture a échoué, le joueur choisit de réessayer,
	## d'annuler ou de quitter sans sauvegarder.
	quit_save_popup = _make_modal_overlay("QuitSavePopup", 0.80)
	var center := CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	quit_save_popup.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(620, 0)
	panel.add_theme_stylebox_override("panel", _sb(Color(0.11, 0.075, 0.065, 0.99), C_DANGER.darkened(0.10), 3, 22, 18.0, true))
	center.add_child(panel)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	panel.add_child(vb)
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 10)
	vb.add_child(head)
	head.add_child(HudGlyph.new("warning", C_DANGER, 28.0))
	head.add_child(_mk_label("SAUVEGARDE IMPOSSIBLE", 22, C_WHITE_WARM))
	vb.add_child(_hsep())
	quit_save_body = _mk_label("", 14, C_TEXT, true)
	quit_save_body.name = "QuitSaveBody"
	quit_save_body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(quit_save_body)
	quit_save_hint = _mk_label("", 12, C_MUTED, true)
	quit_save_hint.name = "QuitSaveHint"
	quit_save_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(quit_save_hint)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 10)
	vb.add_child(buttons)
	quit_save_cancel_button = Button.new()
	quit_save_cancel_button.name = "QuitSaveCancelButton"
	quit_save_cancel_button.text = "ANNULER"
	quit_save_cancel_button.custom_minimum_size = Vector2(120, 44)
	quit_save_cancel_button.tooltip_text = "Revenir au jeu sans fermer"
	quit_save_cancel_button.pressed.connect(_on_quit_save_cancel_pressed)
	_style_button(quit_save_cancel_button, C_NAVY_BTN, C_TEXT, C_BTN_BORDER, 13, 10, 8)
	buttons.add_child(quit_save_cancel_button)
	quit_save_skip_button = Button.new()
	quit_save_skip_button.name = "QuitSaveSkipButton"
	quit_save_skip_button.text = "QUITTER SANS SAUVEGARDER"
	quit_save_skip_button.custom_minimum_size = Vector2(230, 44)
	quit_save_skip_button.tooltip_text = "Fermer le jeu sans enregistrer les dernières actions"
	quit_save_skip_button.pressed.connect(_on_quit_save_skip_pressed)
	_style_button(quit_save_skip_button, Color(0.62, 0.11, 0.12), C_PET_TEXT, Color(1.0, 0.45, 0.47), 13, 10, 8)
	buttons.add_child(quit_save_skip_button)
	quit_save_retry_button = Button.new()
	quit_save_retry_button.name = "QuitSaveRetryButton"
	quit_save_retry_button.text = "RÉESSAYER"
	quit_save_retry_button.custom_minimum_size = Vector2(150, 44)
	quit_save_retry_button.tooltip_text = "Tenter d'enregistrer la partie puis fermer"
	quit_save_retry_button.pressed.connect(_on_quit_save_retry_pressed)
	_style_button(quit_save_retry_button, C_PET_GREEN, C_PET_DARK, Color(0.66, 0.95, 0.62), 13, 10, 8)
	buttons.add_child(quit_save_retry_button)

func _configure_quit_save_failure(message: String, can_retry: bool) -> void:
	if quit_save_body != null:
		quit_save_body.text = message
	if quit_save_hint != null:
		quit_save_hint.text = "Vérifiez l'espace disque et les droits du dossier, puis réessayez." if can_retry else "Annulez pour revenir au jeu, ou quittez sans sauvegarder. Vos actions de cette session ne seront pas enregistrées."
	if quit_save_retry_button != null:
		quit_save_retry_button.visible = can_retry
		quit_save_retry_button.disabled = not can_retry

func _focus_quit_save_button(can_retry: bool) -> void:
	if not is_inside_tree():
		return
	if can_retry and quit_save_retry_button != null:
		quit_save_retry_button.grab_focus()
	elif quit_save_cancel_button != null:
		quit_save_cancel_button.grab_focus()

func open_quit_save_failure(message: String, can_retry: bool = true) -> void:
	if quit_save_popup == null:
		return
	_configure_quit_save_failure(message, can_retry)
	quit_save_popup.visible = true
	_sync_modal_focus()
	if world != null:
		world.input_locked = blocks_world_input()
	_focus_quit_save_button(can_retry)

func update_quit_save_failure(message: String, can_retry: bool = true) -> void:
	if quit_save_popup == null or not quit_save_popup.visible:
		return
	_configure_quit_save_failure(message, can_retry)
	_focus_quit_save_button(can_retry)

func close_quit_save_failure() -> void:
	if quit_save_popup == null or not quit_save_popup.visible:
		return
	quit_save_popup.visible = false
	_sync_modal_focus()
	if world != null:
		world.input_locked = blocks_world_input()

func _on_quit_save_retry_pressed() -> void:
	quit_retry_requested.emit()

func _on_quit_save_skip_pressed() -> void:
	quit_without_save_confirmed.emit()

func _on_quit_save_cancel_pressed() -> void:
	## Le HUD émet l'intention ; Main reste le seul propriétaire de l'état de fermeture.
	quit_cancel_requested.emit()

func _configure_save_warning(mode: String, error_text: String = "") -> void:
	_save_warning_error_visible = error_text != ""
	var backup_mode := mode == "backup" and error_text == ""
	if save_warning_body != null:
		if error_text != "":
			save_warning_body.text = error_text
		elif backup_mode:
			save_warning_body.text = "La sauvegarde principale est illisible.\nUne copie de secours a été chargée en mémoire, mais elle n'est pas encore enregistrée.\nL'ancien fichier est conservé et la sauvegarde automatique est suspendue jusqu'à votre choix."
		else:
			save_warning_body.text = "La sauvegarde est illisible.\nElle n'a pas été modifiée et la sauvegarde automatique est suspendue pour la protéger.\nVous pouvez jouer sans sauvegarder, ou effacer l'ancienne sauvegarde pour recommencer."
	if save_warning_backup_button != null:
		save_warning_backup_button.visible = backup_mode
	if save_warning_close_button != null:
		save_warning_close_button.visible = not backup_mode
	if save_warning_new_game_button != null:
		save_warning_new_game_button.visible = true

func _on_save_recovery_required(kind: String, preserved_path: String) -> void:
	_save_warning_preserved_path = preserved_path
	call_deferred("_open_save_warning_popup", kind)

func _open_save_warning_popup(kind: String = "") -> void:
	if game == null or save_warning_popup == null:
		return
	var mode := kind if kind != "" else game.save_recovery_mode()
	if mode == "":
		mode = "blocked" if game.has_failed_migration_lock() else ""
	if mode == "":
		return
	if menu_open:
		_set_menu_open(false)
	if daily_popup != null and daily_popup.visible:
		_close_daily_popup()
	if offline_popup != null and offline_popup.visible:
		_close_offline_popup()
	if room_panel != null and room_panel.visible:
		_close_room_panel()
	_close_settings_panel()
	_close_level_page()
	_close_stats_panel()
	_hide_level_tip()
	hide_tutorial_pointer()
	_close_help_popup()
	_configure_save_warning(mode)
	save_warning_popup.visible = true
	_sync_modal_focus()
	if world != null:
		world.input_locked = blocks_world_input()
	if mode == "backup" and save_warning_backup_button != null and is_inside_tree():
		save_warning_backup_button.grab_focus()
	elif save_warning_new_game_button != null and is_inside_tree():
		save_warning_new_game_button.grab_focus()

func _close_save_warning_popup() -> void:
	if save_warning_popup != null:
		save_warning_popup.visible = false
	_save_warning_error_visible = false
	_sync_modal_focus()
	if world != null:
		world.input_locked = blocks_world_input()

func _save_warning_can_close() -> bool:
	return _save_warning_error_visible or game == null or game.save_recovery_mode() != "backup"

func _on_save_backup_accept_pressed() -> void:
	if game == null:
		return
	if game.accept_save_recovery():
		_close_save_warning_popup()
		if not game.last_offline_summary.is_empty():
			_open_offline_popup()
	else:
		var mode := game.save_recovery_mode()
		if mode == "":
			mode = "blocked"
		_configure_save_warning(mode, "Impossible d'enregistrer la copie de secours. L'ancien fichier est conservé.")

func _on_save_new_game_pressed() -> void:
	if game == null:
		return
	game.new_game()
	_close_save_warning_popup()

func _on_save_warning_close_pressed() -> void:
	if not _save_warning_can_close():
		return
	_close_save_warning_popup()

func is_modal_open() -> bool:
	return (daily_popup != null and daily_popup.visible) or (offline_popup != null and offline_popup.visible) or (save_warning_popup != null and save_warning_popup.visible) or (quit_save_popup != null and quit_save_popup.visible)

func blocks_world_input() -> bool:
	return menu_open or settings_open or level_page_open or stats_open or is_modal_open()

func _modal_popups() -> Array[Control]:
	var out: Array[Control] = []
	for raw in [daily_popup, offline_popup, save_warning_popup, quit_save_popup]:
		if raw != null and is_instance_valid(raw):
			out.append(raw as Control)
	return out

func _top_visible_modal() -> Control:
	var top: Control = null
	for popup in _modal_popups():
		if popup.visible:
			top = popup
	return top

func _is_inside_modal_popup(ctrl: Control) -> bool:
	for popup in _modal_popups():
		if ctrl == popup or popup.is_ancestor_of(ctrl):
			return true
	return false

func _sync_modal_focus() -> void:
	## Un seul propriétaire du focus : la modale visible du dessus. Les boutons des
	## modales empilées dessous et du décor sont neutralisés, puis restaurés à la fermeture.
	var top := _top_visible_modal()
	if top == null:
		for id in _bg_focus_saved.keys():
			var ctrl := instance_from_id(int(id)) as Control
			if is_instance_valid(ctrl):
				ctrl.focus_mode = int(_bg_focus_saved[id])
		_bg_focus_saved.clear()
		return
	# Les boutons déjà mémorisés sous une autre modale sont restaurés pour être recalculés.
	for id in _bg_focus_saved.keys():
		var ctrl := instance_from_id(int(id)) as Control
		if not is_instance_valid(ctrl):
			_bg_focus_saved.erase(id)
			continue
		if _is_inside_modal_popup(ctrl):
			ctrl.focus_mode = int(_bg_focus_saved[id])
			_bg_focus_saved.erase(id)
	var background_disabled := false
	for id in _bg_focus_saved.keys():
		var ctrl := instance_from_id(int(id)) as Control
		if is_instance_valid(ctrl) and not _is_inside_modal_popup(ctrl):
			background_disabled = true
			break
	if not background_disabled:
		for ch in root.get_children():
			if ch == toast_box or _modal_popups().has(ch as Control):
				continue
			_disable_focus_recursive(ch)
	for popup in _modal_popups():
		if popup == top or not popup.visible:
			continue
		_disable_focus_recursive(popup)

func _disable_focus_recursive(node: Node) -> void:
	if node is BaseButton:
		var btn := node as BaseButton
		if btn.focus_mode != Control.FOCUS_NONE:
			_bg_focus_saved[btn.get_instance_id()] = btn.focus_mode
			btn.focus_mode = Control.FOCUS_NONE
	for ch in node.get_children():
		_disable_focus_recursive(ch)

func _refresh_daily_button() -> void:
	if game == null or daily_button == null:
		return
	var avail: bool = game.daily_available()
	var key := "avail" if avail else "claimed"
	if key != _daily_style_key:
		_daily_style_key = key
		if avail:
			_style_button(daily_button, C_GOLD, C_ON_ACCENT, C_WHITE_WARM, 12, 8, 7)
		else:
			_style_button(daily_button, C_NAVY_BTN, C_MUTED, C_BTN_BORDER, 12, 8, 7)
	if daily_badge != null:
		daily_badge.visible = avail
	if avail:
		daily_button.tooltip_text = "Cadeau du jour %d/%d disponible !" % [game.daily_upcoming_day(), TycoonGame.DAILY_REWARDS.size()]
	else:
		daily_button.tooltip_text = "Cadeau du jour récupéré — revenez demain."

func _on_daily_pressed() -> void:
	if daily_popup != null and daily_popup.visible:
		_close_daily_popup()
	else:
		_open_daily_popup()

func _open_daily_popup() -> void:
	if game == null or daily_popup == null:
		return
	if offline_popup != null and offline_popup.visible:
		return
	if menu_open:
		_set_menu_open(false)
	if room_panel != null and room_panel.visible:
		_close_room_panel()
	_close_settings_panel()
	_close_level_page()
	_close_stats_panel()
	_hide_level_tip()
	hide_tutorial_pointer()
	_close_help_popup()
	_refresh_daily_popup()
	daily_popup.visible = true
	_sync_modal_focus()
	if world != null:
		world.input_locked = blocks_world_input()
	if daily_claim_button != null and not daily_claim_button.disabled and is_inside_tree():
		daily_claim_button.grab_focus()

func _close_daily_popup() -> void:
	if daily_popup != null:
		daily_popup.visible = false
	_sync_modal_focus()
	if world != null:
		world.input_locked = blocks_world_input()

func _refresh_daily_popup() -> void:
	if game == null or daily_tiles_box == null:
		return
	_clear_children(daily_tiles_box)
	var avail: bool = game.daily_available()
	var focus_day: int = game.daily_upcoming_day()
	var claimed_count: int = game.daily_claimed_days()
	var day_count: int = TycoonGame.DAILY_REWARDS.size()
	for i in day_count:
		var day_idx := i + 1
		var reward: Dictionary = game.daily_reward_for_day(day_idx)
		var is_claimed := day_idx <= claimed_count
		var is_today := avail and day_idx == focus_day
		var bg: Color
		var border: Color
		var border_w := 1
		var title_col: Color
		var money_col: Color
		var rep_col: Color
		var status_txt := "À VENIR"
		var status_col: Color = C_MUTED.darkened(0.1)
		if is_today:
			bg = Color(0.25, 0.18, 0.055, 0.98)
			border = C_GOLD
			border_w = 3
			title_col = C_GOLD
			money_col = C_GOLD
			rep_col = C_MINT
			status_txt = "AUJOURD'HUI"
			status_col = C_GOLD
		elif is_claimed:
			bg = Color(0.065, 0.20, 0.15, 0.96)
			border = C_MINT.darkened(0.2)
			border_w = 2
			title_col = C_MINT
			money_col = C_TEXT
			rep_col = C_MINT
			status_txt = "RÉCUPÉRÉ"
			status_col = C_MINT
		else:
			bg = C_PANEL_LOCKED
			border = C_BORDER
			title_col = C_MUTED
			money_col = C_MUTED
			rep_col = C_MUTED.darkened(0.05)
		var tile := PanelContainer.new()
		tile.custom_minimum_size = Vector2(92, 140)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_theme_stylebox_override("panel", _sb(bg, border, border_w, 14, 8.0, is_today))
		daily_tiles_box.add_child(tile)
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 3)
		tv.alignment = BoxContainer.ALIGNMENT_CENTER
		tv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tile.add_child(tv)
		var day_lbl := _mk_label("JOUR %d" % day_idx, 11, title_col)
		day_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tv.add_child(day_lbl)
		var glyph_center := CenterContainer.new()
		glyph_center.custom_minimum_size = Vector2(0, 34)
		glyph_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var glyph_kind := "gift" if day_idx == day_count else ("star" if day_idx == day_count - 1 else "coin")
		glyph_center.add_child(HudGlyph.new(glyph_kind, C_GOLD if (is_today or is_claimed) else C_MUTED, 28.0))
		tv.add_child(glyph_center)
		var money_lbl := _mk_label("+%s" % game.fmt_money(float(reward.get("money", 0.0))), 14, money_col)
		money_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tv.add_child(money_lbl)
		var rep_lbl := _mk_label("+%d rép." % int(reward.get("rep", 0.0)), 11, rep_col)
		rep_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tv.add_child(rep_lbl)
		var st_lbl := _mk_label(status_txt, 9, status_col)
		st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tv.add_child(st_lbl)
	if avail:
		if claimed_count > 0:
			daily_streak_label.text = "Série : %d %s · aujourd'hui : jour %d / %d" % [claimed_count, "jour" if claimed_count <= 1 else "jours", focus_day, day_count]
		else:
			daily_streak_label.text = "Commencez une série : jour 1 / %d" % day_count
		daily_claim_button.disabled = false
		daily_claim_button.text = "RÉCUPÉRER"
		_style_button(daily_claim_button, C_ORANGE, C_ON_ACCENT, C_WHITE_WARM, 15, 12, 10)
	else:
		var streak := int(game.daily_streak)
		daily_streak_label.text = "Cadeau récupéré aujourd'hui · série : %d %s · revenez demain !" % [streak, "jour" if streak <= 1 else "jours"]
		daily_claim_button.disabled = true
		daily_claim_button.text = "DÉJÀ RÉCUPÉRÉ"
		_style_button(daily_claim_button, C_NAVY_BTN, C_MUTED, C_BTN_BORDER, 14, 12, 10)

func _on_daily_claim_pressed() -> void:
	if game == null:
		return
	if game.claim_daily_reward():
		game.save_game()
		_refresh_daily_popup()
		_refresh_top_bar()

func _offline_detail_row(grid: GridContainer, caption: String, value: String, color: Color = C_TEXT) -> void:
	var cap := _mk_label(caption, 13, C_MUTED)
	cap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	grid.add_child(cap)
	var val := _mk_label(value, 13, color)
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	grid.add_child(val)

func _on_offline_report(_text: String) -> void:
	call_deferred("_open_offline_popup")

func _open_offline_popup() -> void:
	if game == null or offline_popup == null or game.last_offline_summary.is_empty():
		return
	if save_warning_popup != null and save_warning_popup.visible:
		return
	if menu_open:
		_set_menu_open(false)
	if daily_popup != null and daily_popup.visible:
		_close_daily_popup()
	if room_panel != null and room_panel.visible:
		_close_room_panel()
	_close_settings_panel()
	_close_level_page()
	_close_stats_panel()
	_hide_level_tip()
	hide_tutorial_pointer()
	_close_help_popup()
	_refresh_offline_popup()
	offline_popup.visible = true
	_sync_modal_focus()
	if world != null:
		world.input_locked = blocks_world_input()
	if offline_dismiss_button != null and is_inside_tree():
		offline_dismiss_button.grab_focus()

func _close_offline_popup() -> void:
	if offline_popup != null:
		offline_popup.visible = false
	_sync_modal_focus()
	if world != null:
		world.input_locked = blocks_world_input()

func _refresh_offline_popup() -> void:
	if game == null or offline_body == null:
		return
	_clear_children(offline_body)
	var s: Dictionary = game.last_offline_summary
	if s.is_empty():
		return
	var elapsed := float(s.get("elapsed", 0.0))
	var duration := game.fmt_duration(elapsed)
	var hero := PanelContainer.new()
	hero.add_theme_stylebox_override("panel", _sb(Color(0.17, 0.13, 0.045, 0.96), C_GOLD.darkened(0.18), 2, 16, 12.0, false))
	offline_body.add_child(hero)
	var hvb := VBoxContainer.new()
	hvb.add_theme_constant_override("separation", 4)
	hvb.alignment = BoxContainer.ALIGNMENT_CENTER
	hero.add_child(hvb)
	var gc := CenterContainer.new()
	gc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gc.add_child(HudGlyph.new("gift", C_GOLD, 40.0))
	hvb.add_child(gc)
	var big := _mk_label("+%s" % game.fmt_money(float(s.get("money", 0.0))), 28, C_GOLD)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hvb.add_child(big)
	var gains := _mk_label("+%s rép.   ·   +%d XP" % [game.fmt_num(float(s.get("reputation", 0.0)), 1), int(s.get("xp", 0))], 14, C_MINT)
	gains.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hvb.add_child(gains)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 5)
	offline_body.add_child(grid)
	_offline_detail_row(grid, "Absence", duration)
	_offline_detail_row(grid, "Réparations terminées", str(int(s.get("repairs", 0))))
	var contracts := int(s.get("contracts", 0))
	if contracts > 0:
		_offline_detail_row(grid, "Contrats livrés", str(contracts), C_GOLD)
	_offline_detail_row(grid, "Établis actifs", str(int(s.get("staffed_benches", 1))))

func _on_offline_dismiss_pressed() -> void:
	if game == null:
		return
	game.dismiss_offline_report()
	_close_offline_popup()
