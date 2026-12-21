class_name PlacementManager
extends Node3D
## Unique point d'entrée pour construire, déplacer ou retirer un bâtiment plaçable.
## - valide toujours via PlacementValidator avant toute création (y compris au confirm) ;
## - création atomique : toute étape qui échoue annule l'ensemble (grille, visuel, paiement) ;
## - paiement débité uniquement après validation et enregistrement dans la grille ;
## - scan complet de la scène pour détecter chevauchements, murs, hors-zone et désalignements.
## Aucun autre script n'instancie ni ne positionne un objet placé.

signal placement_changed(active: bool)
signal preview_updated(result: Dictionary)
signal placed(record: Dictionary)
signal moved(record: Dictionary)
signal removed(record: Dictionary)

const REFUND_RATIO := 0.5

var game: TycoonGame
var grid: GridManager
var validator: PlacementValidator
var preview: GridPlacementPreview
var visual_factory: Callable
var objects_root: Node3D
var restore_issues: Array = []

var active_mode: String = ""
var active_building_id: String = ""
var active_uid: String = ""
var active_data: BuildingData
var preview_anchor: Vector2i = Vector2i.ZERO
var preview_rotation: int = 0
var preview_valid: bool = false
var preview_result: Dictionary = {}
## Nombre de validations complètes lancées par l'aperçu (une seule par changement de
## cellule, de rotation ou d'objet ; jamais à chaque frame).
var preview_validation_count: int = 0

var _next_uid: int = 1


func setup(p_game: TycoonGame, p_grid: GridManager, p_visual_factory: Callable) -> void:
	game = p_game
	grid = p_grid
	visual_factory = p_visual_factory
	validator = PlacementValidator.new(grid)
	objects_root = Node3D.new()
	objects_root.name = "PlacedObjects"
	add_child(objects_root)
	preview = GridPlacementPreview.new()
	add_child(preview)
	preview.setup(grid, visual_factory)
	_next_uid = 1


func is_active() -> bool:
	return active_mode != ""


func get_active_data() -> BuildingData:
	return active_data


func get_active_uid() -> String:
	return active_uid


func get_preview_result() -> Dictionary:
	return preview_result


func get_preview_anchor() -> Vector2i:
	return preview_anchor


func get_preview_rotation() -> int:
	return preview_rotation


func is_preview_valid() -> bool:
	return is_active() and preview_valid


func get_preview_validation_count() -> int:
	return preview_validation_count


# ───────────────────────────── Démarrage / aperçu ─────────────────────────────

func begin_place(building_id: String, default_anchor = null, rotation_deg: int = 0) -> bool:
	var data := BuildingCatalog.by_id(building_id)
	if data == null:
		return false
	return _begin_place_data(data, default_anchor, rotation_deg)


func begin_place_data(data: BuildingData, default_anchor = null, rotation_deg: int = 0) -> bool:
	## Variante pour les BuildingData construits en mémoire (tests, outils).
	return _begin_place_data(data, default_anchor, rotation_deg)


func _begin_place_data(data: BuildingData, default_anchor, rotation_deg: int) -> bool:
	if data == null or grid == null or validator == null:
		return false
	if is_active():
		_clear_active_state()
	active_mode = "place"
	active_building_id = data.id
	active_uid = ""
	active_data = data
	var rot := posmod(rotation_deg, 360)
	preview_rotation = rot
	if default_anchor is Vector2i:
		preview_anchor = default_anchor as Vector2i
	else:
		preview_anchor = _default_anchor(data, rot)
		preview_anchor = _find_valid_anchor(data, rot, preview_anchor)
	active_mode = "place"
	_show_preview(data, preview_anchor, rot, "", false)
	placement_changed.emit(true)
	return true


func begin_move(uid: String) -> bool:
	if grid == null or validator == null or not grid.has_object(uid):
		return false
	var rec := grid.get_object(uid)
	var data := _record_data(rec)
	if data == null:
		return false
	if is_active():
		_clear_active_state()
	active_mode = "move"
	active_uid = uid
	active_building_id = data.id
	active_data = data
	preview_anchor = rec.anchor
	preview_rotation = posmod(int(rec.rotation), 360)
	_show_preview(data, preview_anchor, preview_rotation, uid, true)
	placement_changed.emit(true)
	return true


func set_preview_anchor(anchor: Vector2i) -> void:
	if not is_active() or active_data == null:
		return
	if anchor == preview_anchor:
		return
	preview_anchor = anchor
	_show_preview(active_data, preview_anchor, preview_rotation, active_uid if active_mode == "move" else "", active_mode == "move")


func rotate_preview() -> void:
	## Passe à la rotation suivante par pas de 90°. Le validateur refuse ensuite les
	## rotations non autorisées (bâtiment ou case), ce qui affiche la raison au joueur.
	if not is_active() or active_data == null:
		return
	preview_rotation = posmod(preview_rotation + 90, 360)
	_show_preview(active_data, preview_anchor, preview_rotation, active_uid if active_mode == "move" else "", active_mode == "move")


func cancel_active() -> void:
	if not is_active():
		return
	_clear_active_state()
	placement_changed.emit(false)


func _clear_active_state() -> void:
	active_mode = ""
	active_uid = ""
	active_building_id = ""
	active_data = null
	preview_valid = false
	preview_result = {}
	if preview != null:
		preview.clear()


func _show_preview(data: BuildingData, anchor: Vector2i, rot: int, ignore_uid: String, is_move: bool) -> void:
	preview_validation_count += 1
	var ctx := _make_context(data, anchor, rot, ignore_uid, not is_move)
	var result := validator.validate(ctx)
	_apply_preview_result(data, anchor, rot, result)


func _apply_preview_result(data: BuildingData, anchor: Vector2i, rot: int, result: Dictionary) -> void:
	preview_valid = bool(result.get("valid", false))
	preview_result = result
	if preview != null:
		preview.show_for(data, rot, anchor, result)
	preview_updated.emit(result.duplicate(true))


func confirm_preview() -> Dictionary:
	## Revalide toujours au moment de confirmer : l'UI n'est jamais crue sur parole.
	if not is_active() or active_data == null:
		return _rejection("Aucun placement en cours.", "inactive")
	var ctx := _make_context(active_data, preview_anchor, preview_rotation, active_uid if active_mode == "move" else "", active_mode == "place")
	var check := validator.validate(ctx)
	if not bool(check.get("valid", false)):
		_apply_preview_result(active_data, preview_anchor, preview_rotation, check)
		return check
	if active_mode == "move":
		var move_res := move_object(active_uid, preview_anchor, preview_rotation)
		if bool(move_res.get("valid", false)):
			_finish_active_mode()
		else:
			_apply_preview_result(active_data, preview_anchor, preview_rotation, move_res)
		return move_res
	var place_res := place_with_data(active_data, preview_anchor, preview_rotation)
	if bool(place_res.get("valid", false)):
		_finish_active_mode()
	else:
		_apply_preview_result(active_data, preview_anchor, preview_rotation, place_res)
	return place_res


func _finish_active_mode() -> void:
	_clear_active_state()
	placement_changed.emit(false)


# ───────────────────────────── Construction ─────────────────────────────

func place_object(building_id: String, anchor: Vector2i, rotation_deg: int) -> Dictionary:
	var data := BuildingCatalog.by_id(building_id)
	if data == null:
		return _rejection("Type de bâtiment inconnu : %s." % building_id, "config")
	return place_with_data(data, anchor, rotation_deg)


func place_with_data(data: BuildingData, anchor: Vector2i, rotation_deg: int) -> Dictionary:
	## Création atomique : validation -> visuel -> occupation grille -> paiement -> enregistrement.
	if grid == null or validator == null:
		return _rejection("Grille de placement indisponible.", "grid")
	var rot := posmod(rotation_deg, 360)
	var ctx := _make_context(data, anchor, rot, "", true)
	var check := validator.validate(ctx)
	if not bool(check.get("valid", false)):
		return check
	if data == null:
		return _rejection("Type de bâtiment inconnu.", "config")
	var footprint := data.footprint_cells(rot)
	var visual := _instantiate_visual(data, rot, footprint)
	if visual == null:
		return _rejection("Impossible de créer le bâtiment (instanciation échouée).", "instantiate")
	var uid := _allocate_uid()
	var rect := data.footprint_rect(anchor, rot)
	var meta := _record_meta(data, anchor, rot)
	if not grid.occupy(rect, uid, GridManager.KIND_PLACED, data.id, meta):
		_free_visual(visual)
		return _rejection("Impossible de réserver les cases dans la grille.", "grid_occupy")
	var paid := _charge_cost(data.cost)
	if not paid:
		grid.release(uid)
		_free_visual(visual)
		return _rejection("Fonds insuffisants : %s requis pour %s." % [fmt_money(data.cost), data.display_name], "funds")
	var floor_y := _floor_y_at(anchor)
	if not _attach_visual(visual, uid, data, rect, rot, floor_y):
		grid.release(uid)
		_free_visual(visual)
		_refund_cost(data.cost)
		return _rejection("Impossible d'ajouter le bâtiment à la scène.", "attach")
	var rec := _make_game_record(uid, data, anchor, rot)
	_append_game_record(rec)
	if game != null:
		game._notify()
	placed.emit(rec.duplicate())
	return {
		"valid": true, "reasons": [], "codes": [],
		"uid": uid, "record": rec.duplicate(), "building_id": data.id,
	}


# ───────────────────────────── Déplacement / retrait ─────────────────────────────

func move_object(uid: String, anchor: Vector2i, rotation_deg: int) -> Dictionary:
	if grid == null or validator == null or not grid.has_object(uid):
		return _rejection("Bâtiment introuvable dans la grille.", "unknown_uid")
	var rec := grid.get_object(uid)
	var data := _record_data(rec)
	if data == null:
		return _rejection("Type de bâtiment inconnu.", "config")
	var rot := posmod(rotation_deg, 360)
	var check := validator.validate(_make_context(data, anchor, rot, uid, false))
	if not bool(check.get("valid", false)):
		return check
	var old_rect: Rect2i = rec.cells
	var old_meta := _meta_from_record(rec)
	var footprint := data.footprint_cells(rot)
	var visual := _instantiate_visual(data, rot, footprint)
	if visual == null:
		return _rejection("Impossible de créer le bâtiment (instanciation échouée).", "instantiate")
	var new_rect := data.footprint_rect(anchor, rot)
	var meta := _record_meta(data, anchor, rot)
	if not grid.move_occupant(uid, new_rect, meta):
		_free_visual(visual)
		return _rejection("Impossible de déplacer le bâtiment dans la grille.", "grid_move")
	var old_visual := _visual_for(uid)
	var floor_y := _floor_y_at(anchor)
	if not _attach_visual(visual, uid, data, new_rect, rot, floor_y):
		# Annulation atomique : on remet l'occupant et ses métadonnées d'origine.
		grid.move_occupant(uid, old_rect, old_meta)
		_free_visual(visual)
		if old_visual != null and is_instance_valid(old_visual):
			old_visual.visible = true
		return _rejection("Impossible d'ajouter le bâtiment déplacé à la scène.", "attach")
	if old_visual != null and is_instance_valid(old_visual):
		if old_visual.get_parent() != null:
			old_visual.get_parent().remove_child(old_visual)
		old_visual.queue_free()
	_update_game_record(uid, data, anchor, rot)
	if game != null:
		game._notify()
	var out := _make_game_record(uid, data, anchor, rot)
	moved.emit(out.duplicate())
	return {"valid": true, "reasons": [], "codes": [], "uid": uid, "record": out.duplicate(), "building_id": data.id}


func remove_object(uid: String, refund_ratio: float = REFUND_RATIO) -> Dictionary:
	if grid == null:
		return _rejection("Bâtiment introuvable dans la grille.", "unknown_uid")
	if not grid.has_object(uid):
		# Enregistrement non restauré (conflit apparu après sauvegarde) : le retrait
		# supprime l'entrée de sauvegarde sans objet ni remboursement, pour que le
		# joueur ne reste pas bloqué avec un élément impossible à retirer.
		var idx := _find_game_record_index(uid)
		if idx < 0:
			return _rejection("Bâtiment introuvable dans la grille.", "unknown_uid")
		var entry: Dictionary = game.placed_objects[idx]
		var bid := str(entry.get("building_id", ""))
		var anchor_entry := Vector2i(int(entry.get("cell_x", 0)), int(entry.get("cell_z", 0)))
		var rot_entry := int(entry.get("rotation", 0))
		_remove_game_record(uid)
		for i in range(restore_issues.size() - 1, -1, -1):
			if str((restore_issues[i] as Dictionary).get("uid", "")) == uid:
				restore_issues.remove_at(i)
		if active_uid == uid:
			cancel_active()
		if game != null:
			game._notify()
		var out_u := {"uid": uid, "building_id": bid, "cell_x": anchor_entry.x, "cell_z": anchor_entry.y, "rotation": rot_entry, "refund": 0.0, "unrestored": true}
		removed.emit(out_u.duplicate())
		return {"valid": true, "reasons": [], "codes": [], "uid": uid, "record": out_u.duplicate(), "refund": 0.0, "unrestored": true, "building_id": bid}
	var rec := grid.get_object(uid)
	var data := _record_data(rec)
	var bid_name := str(rec.get("building_id", ""))
	var anchor: Vector2i = rec.anchor
	var visual := _visual_for(uid)
	# Retrait atomique : grille -> visuel -> sauvegarde -> remboursement.
	if not grid.release(uid):
		return _rejection("Impossible de libérer les cases du bâtiment.", "release")
	if visual != null and is_instance_valid(visual):
		if visual.get_parent() != null:
			visual.get_parent().remove_child(visual)
		visual.queue_free()
	_remove_game_record(uid)
	var refund := 0.0
	if game != null and data != null and data.cost > 0.0 and refund_ratio > 0.0:
		refund = floor(data.cost * clampf(refund_ratio, 0.0, 1.0))
		if refund > 0.0:
			game._add_money_no_notify(refund)
	if active_uid == uid:
		cancel_active()
	if game != null:
		game._notify()
	var out := {"uid": uid, "building_id": bid_name, "cell_x": anchor.x, "cell_z": anchor.y, "rotation": int(rec.get("rotation", 0)), "refund": refund}
	removed.emit(out.duplicate())
	return {"valid": true, "reasons": [], "codes": [], "uid": uid, "record": out.duplicate(), "refund": refund, "building_id": bid_name}


# ───────────────────────────── Restauration sauvegarde ─────────────────────────────

func restore_from_game() -> int:
	## Reconstruit les objets placés depuis game.placed_objects. Chaque entrée repasse
	## par le validateur (sans contrôle de fonds) : aucune position invalide n'est recréée.
	_clear_all_objects()
	restore_issues.clear()
	if grid == null or game == null:
		return 0
	var restored := 0
	for raw in game.placed_objects:
		if typeof(raw) != TYPE_DICTIONARY:
			restore_issues.append({"uid": "", "building_id": "", "anchor": Vector2i.ZERO, "reasons": ["entrée de sauvegarde invalide"]})
			continue
		var entry: Dictionary = raw
		var uid := str(entry.get("uid", ""))
		var bid := str(entry.get("building_id", ""))
		var anchor := Vector2i(int(entry.get("cell_x", 0)), int(entry.get("cell_z", 0)))
		var rot := posmod(int(entry.get("rotation", 0)), 360)
		var data := BuildingCatalog.by_id(bid)
		if uid == "" or data == null:
			restore_issues.append({"uid": uid, "building_id": bid, "anchor": anchor, "rotation": rot, "reasons": ["bâtiment inconnu ou identifiant vide"]})
			continue
		if grid.has_object(uid):
			restore_issues.append({"uid": uid, "building_id": bid, "anchor": anchor, "rotation": rot, "reasons": ["identifiant déjà présent dans la grille"]})
			continue
		var check := validator.validate(_make_context(data, anchor, rot, "", false))
		if not bool(check.get("valid", false)):
			restore_issues.append({"uid": uid, "building_id": bid, "anchor": anchor, "rotation": rot, "reasons": check.reasons.duplicate()})
			push_warning("[Grid] Objet %s (%s) non restauré : %s" % [uid, bid, " ; ".join(check.reasons)])
			continue
		var footprint := data.footprint_cells(rot)
		var visual := _instantiate_visual(data, rot, footprint)
		if visual == null:
			restore_issues.append({"uid": uid, "building_id": bid, "anchor": anchor, "rotation": rot, "reasons": ["instanciation impossible"]})
			continue
		var meta := _record_meta(data, anchor, rot)
		if not grid.restore_object(uid, bid, anchor, rot, footprint, meta):
			_free_visual(visual)
			restore_issues.append({"uid": uid, "building_id": bid, "anchor": anchor, "rotation": rot, "reasons": ["occupation de la grille refusée"]})
			continue
		var rect := Rect2i(anchor, footprint)
		if not _attach_visual(visual, uid, data, rect, rot, _floor_y_at(anchor)):
			grid.release(uid)
			_free_visual(visual)
			restore_issues.append({"uid": uid, "building_id": bid, "anchor": anchor, "rotation": rot, "reasons": ["ajout à la scène impossible"]})
			continue
		restored += 1
	return restored


func _clear_all_objects() -> void:
	if is_active():
		_clear_active_state()
		placement_changed.emit(false)
	if objects_root != null:
		for ch in objects_root.get_children():
			objects_root.remove_child(ch)
			ch.queue_free()
	if grid != null:
		grid.clear_objects()


# ───────────────────────────── Scan / rapport ─────────────────────────────

func scan_scene() -> Dictionary:
	## Scanne la scène et retourne un rapport détaillé :
	## chevauchements, objets dans les murs, hors zone, cellules multi-occupées,
	## objets non alignés sur la grille, incohérences visuel/grille/sauvegarde.
	var errors: Array = []
	if grid == null:
		errors.append(_err("no_grid", "PlacementManager", "PlacementManager", Vector3.ZERO, "Grille indisponible."))
		return {"ok": false, "error_count": errors.size(), "errors": errors, "checked_objects": 0, "checked_cells": 0}
	var objects := grid.get_objects()
	var object_uids := objects.keys()
	object_uids.sort()
	var visuals := _visuals_by_uid()
	var cell_claims: Dictionary = {}
	# 1) Cohérence de chaque objet enregistré dans la grille.
	for uid_key in object_uids:
		var uid := str(uid_key)
		var rec: Dictionary = objects[uid_key]
		var data := _record_data(rec)
		var anchor: Vector2i = rec.get("anchor", Vector2i.ZERO)
		var rot := int(rec.get("rotation", 0))
		var cells_rect: Rect2i = rec.get("cells", Rect2i())
		var center := grid.cell_to_world_center(anchor)
		var visual: Node3D = visuals.get(uid, null)
		var obj_name := str(uid)
		var obj_path := "grid/objects/" + uid
		if data != null:
			obj_name = "%s [%s]" % [data.display_name, uid]
		if visual != null and is_instance_valid(visual):
			obj_path = str(visual.get_path())
		if data == null:
			errors.append(_err("unknown_building", obj_name, obj_path, center, "building_id inconnu : %s" % str(rec.get("building_id", ""))))
			continue
		var expected_fp := data.footprint_cells(rot)
		if cells_rect.size != expected_fp or cells_rect.position != anchor or rec.get("footprint", expected_fp) != expected_fp:
			errors.append(_err("footprint_mismatch", obj_name, obj_path, center,
				"Empreinte enregistrée %s ≠ empreinte calculée %s (rotation %d°)." % [str(cells_rect), str(Rect2i(anchor, expected_fp)), rot]))
		var expected_rect := Rect2i(anchor, expected_fp)
		var obj_center := grid.rect_to_world_center(expected_rect)
		# Alignement / appartenance à la grille.
		if not grid.is_inside(anchor):
			errors.append(_err("off_grid", obj_name, obj_path, center, "Ancre (%d, %d) hors grille." % [anchor.x, anchor.y]))
		# Zone, verrouillage, rotation, murs.
		for coord in grid.iter_coords(expected_rect):
			var cell := grid.get_cell(coord)
			if cell == null:
				errors.append(_err("out_of_zone", obj_name, obj_path, grid.cell_to_world_center(coord), "Case (%d, %d) hors de la zone constructible." % [coord.x, coord.y]))
				continue
			if cell.zone_id == "":
				errors.append(_err("out_of_zone", obj_name, obj_path, grid.cell_to_world_center(coord), "Case (%d, %d) hors zone." % [coord.x, coord.y]))
			elif cell.state == GridManager.STATE_RESERVED and cell.occupant_kind == GridManager.KIND_LOCKED:
				errors.append(_err("out_of_zone", obj_name, obj_path, grid.cell_to_world_center(coord), "Case (%d, %d) dans la zone verrouillée %s." % [coord.x, coord.y, cell.zone_id]))
			if not data.allows_zone(cell.zone_type):
				errors.append(_err("out_of_zone", obj_name, obj_path, grid.cell_to_world_center(coord), "Case (%d, %d) de type %s incompatible avec %s." % [coord.x, coord.y, cell.zone_type, data.display_name]))
			if cell.forbidden:
				errors.append(_err("out_of_zone", obj_name, obj_path, grid.cell_to_world_center(coord), "Case (%d, %d) interdite." % [coord.x, coord.y]))
			if not cell.allowed_rotations.has(posmod(rot, 360)):
				errors.append(_err("rotation_not_allowed", obj_name, obj_path, grid.cell_to_world_center(coord), "Rotation %d° interdite sur la case (%d, %d)." % [rot, coord.x, coord.y]))
		if not data.rotation_allowed(rot):
			errors.append(_err("rotation_not_allowed", obj_name, obj_path, center, "Rotation %d° non autorisée pour %s." % [rot, data.display_name]))
		var expanded := data.expanded_rect(anchor, rot, grid.cell_size)
		var obs := grid.obstacle_at_rect(expanded)
		if not obs.is_empty():
			errors.append(_err("in_wall", obj_name, obj_path, center, "L'empreinte (marge comprise) traverse un mur ou un obstacle : %s." % str(obs.get("source", obs.get("id", "obstacle")))))
		# Occupation des cases : réclamations multiples et cohérence avec GridCell.
		for coord in grid.iter_coords(cells_rect):
			if not cell_claims.has(coord):
				cell_claims[coord] = []
			(cell_claims[coord] as Array).append(uid)
			var cell := grid.get_cell(coord)
			if cell != null:
				if cell.state != GridManager.STATE_OCCUPIED or cell.occupant_id != uid:
					errors.append(_err("cell_mismatch", obj_name, obj_path, grid.cell_to_world_center(coord),
						"Case (%d, %d) : état %s / occupant « %s » ≠ objet %s." % [coord.x, coord.y, cell.state, cell.occupant_id, uid]))
		# Visuel associé et alignement.
		if visual == null or not is_instance_valid(visual) or visual.is_queued_for_deletion():
			errors.append(_err("missing_visual", obj_name, obj_path, center, "Aucun visuel placé pour cet objet."))
		else:
			var floor_y := 0.0
			var anchor_cell := grid.get_cell(anchor)
			if anchor_cell != null:
				floor_y = anchor_cell.floor_y
			var expected_pos := Vector3(obj_center.x, floor_y, obj_center.z)
			var delta := visual.position - expected_pos
			if Vector2(delta.x, delta.z).length() > 0.05 or absf(delta.y) > 0.06:
				errors.append(_err("unaligned_visual", obj_name, obj_path, visual.position,
					"Position visuelle %s désalignée (attendu %s sur la grille)." % [str(visual.position), str(expected_pos)]))
			var expected_rot := posmod(rot, 360)
			var actual_rot := posmod(int(round(visual.rotation_degrees.y)), 360)
			if absi(actual_rot - expected_rot) > 1 and absi(actual_rot - expected_rot) < 359:
				errors.append(_err("unaligned_visual", obj_name, obj_path, visual.position,
					"Rotation visuelle %d° ≠ rotation grille %d°." % [actual_rot, expected_rot]))
			var visual_bid := str(visual.get_meta("building_id", ""))
			if visual_bid != data.id:
				errors.append(_err("visual_mismatch", obj_name, obj_path, visual.position,
					"Visuel de type « %s » ≠ bâtiment « %s »." % [visual_bid, data.id]))
		# Cohérence sauvegarde.
		if game != null:
			var gidx := _find_game_record_index(uid)
			if gidx < 0:
				errors.append(_err("missing_save_record", obj_name, obj_path, center, "Objet absent de placed_objects."))
			else:
				var grec: Dictionary = game.placed_objects[gidx]
				var gx := int(grec.get("cell_x", 0))
				var gz := int(grec.get("cell_z", 0))
				if str(grec.get("building_id", "")) != data.id or gx != anchor.x or gz != anchor.y or posmod(int(grec.get("rotation", 0)), 360) != posmod(rot, 360):
					errors.append(_err("save_mismatch", obj_name, obj_path, center,
						"Enregistrement sauvegarde (%s, case %d,%d, %d°) ≠ grille (%s, case %d,%d, %d°)." % [str(grec.get("building_id", "")), gx, gz, int(grec.get("rotation", 0)), data.id, anchor.x, anchor.y, rot]))
	# 1b) Règles propres au jeu : cellules d'accès, contraintes de zone, connectivité.
	if validator != null:
		var rule_error_types := {
			"access": "access_blocked", "required_zone": "zone_constraint",
			"entry_distance": "entry_distance", "connectivity": "path_blocked",
		}
		for uid_key in object_uids:
			var vuid := str(uid_key)
			var vrec: Dictionary = objects[uid_key]
			var vdata := _record_data(vrec)
			if vdata == null:
				continue
			var vanchor: Vector2i = vrec.get("anchor", Vector2i.ZERO)
			var vrot := int(vrec.get("rotation", 0))
			var vres := validator.validate({
				"grid": grid, "data": vdata, "cell": vanchor, "rotation": vrot,
				"ignore_uid": vuid, "check_funds": false, "money": 0.0,
			})
			var vcodes: Array = vres.get("codes", [])
			var vreasons: Array = vres.get("reasons", [])
			for vi in vcodes.size():
				var vcode := str(vcodes[vi])
				if not rule_error_types.has(vcode):
					continue
				var vlabel := "%s [%s]" % [vdata.display_name, vuid]
				var vpath := "grid/objects/" + vuid
				var vvisual: Node3D = visuals.get(vuid, null)
				if vvisual != null and is_instance_valid(vvisual):
					vpath = str(vvisual.get_path())
				errors.append(_err(str(rule_error_types[vcode]), vlabel, vpath, grid.cell_to_world_center(vanchor), str(vreasons[vi])))
		# 1c) Réseau d'ancrages fixes de chaque zone débloquée, même sans objet placé.
		for failure in validator.check_network_connectivity(grid):
			var fzid := str(failure.get("zone_id", ""))
			var fcoord := grid.get_zone_entry_cell(fzid)
			var fpos := grid.cell_to_world_center(fcoord) if fcoord.x >= 0 and fcoord.y >= 0 else Vector3.ZERO
			errors.append(_err("path_blocked", "Ancrages — zone %s" % fzid, "grid/zones/" + fzid, fpos, str(failure.get("reason", ""))))
	# 2) Cellules occupées par plusieurs objets + cellules orphelines.
	for coord_key in cell_claims.keys():
		var coord: Vector2i = coord_key
		var claimants: Array = cell_claims[coord_key]
		if claimants.size() > 1:
			var c3 := grid.cell_to_world_center(coord)
			errors.append(_err("multiple_occupants", " / ".join(claimants), "grid/cells/%d,%d" % [coord.x, coord.y], c3,
				"Case (%d, %d) occupée par %d objets : %s." % [coord.x, coord.y, claimants.size(), ", ".join(claimants)]))
	for coord_key in grid.cells.keys():
		var coord2: Vector2i = coord_key
		var cell := grid.get_cell(coord2)
		if cell == null or cell.state != GridManager.STATE_OCCUPIED:
			continue
		if not cell_claims.has(coord2):
			errors.append(_err("orphan_cell", cell.occupant_id, "grid/cells/%d,%d" % [coord2.x, coord2.y], grid.cell_to_world_center(coord2),
				"Case (%d, %d) occupée par « %s » sans objet enregistré." % [coord2.x, coord2.y, cell.occupant_id]))
	# 3) Chevauchements et distances minimales entre paires d'objets.
	for i in range(object_uids.size()):
		var uid_a := str(object_uids[i])
		var rec_a: Dictionary = objects[object_uids[i]]
		var data_a := _record_data(rec_a)
		if data_a == null:
			continue
		var anchor_a: Vector2i = rec_a.get("anchor", Vector2i.ZERO)
		var rot_a := int(rec_a.get("rotation", 0))
		var base_a := data_a.footprint_rect(anchor_a, rot_a)
		var exp_a := data_a.expanded_rect(anchor_a, rot_a, grid.cell_size)
		for j in range(i + 1, object_uids.size()):
			var uid_b := str(object_uids[j])
			var rec_b: Dictionary = objects[object_uids[j]]
			var data_b := _record_data(rec_b)
			if data_b == null:
				continue
			var anchor_b: Vector2i = rec_b.get("anchor", Vector2i.ZERO)
			var rot_b := int(rec_b.get("rotation", 0))
			var base_b := data_b.footprint_rect(anchor_b, rot_b)
			var exp_b := data_b.expanded_rect(anchor_b, rot_b, grid.cell_size)
			var pos_mid := (grid.rect_to_world_center(base_a) + grid.rect_to_world_center(base_b)) * 0.5
			if base_a.intersects(base_b) or exp_a.intersects(base_b) or base_a.intersects(exp_b) or exp_a.intersects(exp_b):
				errors.append(_err("overlap", "%s & %s" % [uid_a, uid_b], "grid/objects/%s|%s" % [uid_a, uid_b], pos_mid,
					"%s et %s se chevauchent (empreintes ou marges de sécurité)." % [data_a.display_name, data_b.display_name]))
			var required := maxi(data_a.min_distance_cells, data_b.min_distance_cells)
			if required > 0:
				var gap := _rect_gap(base_a, base_b)
				if gap < required:
					errors.append(_err("min_distance", "%s & %s" % [uid_a, uid_b], "grid/objects/%s|%s" % [uid_a, uid_b], pos_mid,
						"%s et %s : écart %d case(s) < distance minimale %d." % [data_a.display_name, data_b.display_name, gap, required]))
	# 4) Visuels orphelins (sans objet enregistré dans la grille).
	if objects_root != null:
		for ch in objects_root.get_children():
			if ch.is_queued_for_deletion():
				continue
			var ch_uid := str(ch.get_meta("placement_uid", ""))
			if ch_uid == "" or not objects.has(ch_uid):
				var pos := (ch as Node3D).position if ch is Node3D else Vector3.ZERO
				errors.append(_err("orphan_visual", str(ch.name), str(ch.get_path()), pos, "Visuel placé sans objet correspondant dans la grille."))
			elif not visuals.has(ch_uid):
				visuals[ch_uid] = ch
	# 5) Enregistrements de sauvegarde non restaurés ou orphelins.
	for issue in restore_issues:
		var iuid := str(issue.get("uid", ""))
		if game != null and iuid != "" and _find_game_record_index(iuid) < 0:
			continue
		var ia: Vector2i = issue.get("anchor", Vector2i.ZERO)
		var ipos := grid.cell_to_world_center(ia)
		var found := false
		for e in errors:
			if str(e.type) == "unrestored_record" and str(e.detail).contains(str(issue.get("uid", "?"))):
				found = true
				break
		if not found:
			errors.append(_err("unrestored_record", "%s [%s]" % [str(issue.get("building_id", "?")), str(issue.get("uid", "?"))], "placed_objects/%s" % str(issue.get("uid", "")), ipos,
				"Enregistrement non restauré : %s" % " ; ".join(issue.get("reasons", []))))
	if game != null:
		var seen_uids: Dictionary = {}
		for raw in game.placed_objects:
			if typeof(raw) != TYPE_DICTIONARY:
				errors.append(_err("invalid_save_record", "placed_objects", "placed_objects", Vector3.ZERO, "Entrée de sauvegarde non valide."))
				continue
			var g_uid := str(raw.get("uid", ""))
			if g_uid == "" or seen_uids.has(g_uid):
				errors.append(_err("invalid_save_record", str(raw.get("building_id", "?")), "placed_objects/" + g_uid, Vector3.ZERO, "Identifiant vide ou dupliqué dans placed_objects."))
				continue
			seen_uids[g_uid] = true
			if not objects.has(g_uid):
				var already := false
				for e2 in errors:
					if str(e2.path) == "placed_objects/" + g_uid:
						already = true
						break
				if not already:
					var d_guess := BuildingCatalog.by_id(str(raw.get("building_id", "")))
					var ga := Vector2i(int(raw.get("cell_x", 0)), int(raw.get("cell_z", 0)))
					var gpos := grid.cell_to_world_center(ga)
					if d_guess == null:
						errors.append(_err("unknown_building", "%s [%s]" % [str(raw.get("building_id", "?")), g_uid], "placed_objects/" + g_uid, gpos, "building_id inconnu dans la sauvegarde."))
					else:
						errors.append(_err("save_without_object", "%s [%s]" % [d_guess.display_name, g_uid], "placed_objects/" + g_uid, gpos, "Objet présent dans placed_objects mais absent de la grille."))
	return {
		"ok": errors.is_empty(), "error_count": errors.size(), "errors": errors,
		"checked_objects": object_uids.size(), "checked_cells": grid.cells.size(),
		"unrestored": restore_issues.size(),
	}


func format_scan_report(report: Dictionary) -> String:
	var lines: Array[String] = []
	if bool(report.get("ok", false)):
		lines.append("Scan grille OK : %d objet(s) placé(s), %d case(s), 0 erreur." % [int(report.get("checked_objects", 0)), int(report.get("checked_cells", 0))])
		return "\n".join(lines)
	lines.append("Scan grille : %d erreur(s) sur %d objet(s) / %d case(s)." % [int(report.get("error_count", 0)), int(report.get("checked_objects", 0)), int(report.get("checked_cells", 0))])
	for e in report.get("errors", []):
		var pos: Array = e.get("position", [0.0, 0.0, 0.0])
		lines.append("- [%s] %s | chemin=%s | position=(%.2f, %.2f, %.2f) | %s" % [str(e.get("type", "")), str(e.get("object", "")), str(e.get("path", "")), float(pos[0]), float(pos[1]), float(pos[2]), str(e.get("detail", ""))])
	return "\n".join(lines)


func _err(type: String, obj: String, path: String, pos: Vector3, detail: String) -> Dictionary:
	return {
		"type": type, "object": obj, "path": path,
		"position": [snappedf(pos.x, 0.01), snappedf(pos.y, 0.01), snappedf(pos.z, 0.01)],
		"detail": detail,
	}


# ───────────────────────────── Validation / contexte ─────────────────────────────

func validate_placement(data: BuildingData, anchor: Vector2i, rotation_deg: int, ignore_uid: String = "", check_funds: bool = true) -> Dictionary:
	if validator == null:
		return _rejection("Validateur indisponible.", "validator")
	return validator.validate(_make_context(data, anchor, posmod(rotation_deg, 360), ignore_uid, check_funds))


func _make_context(data: BuildingData, anchor: Vector2i, rot: int, ignore_uid: String, check_funds: bool) -> Dictionary:
	return {
		"grid": grid, "data": data, "cell": anchor, "rotation": rot,
		"ignore_uid": ignore_uid, "check_funds": check_funds,
		"money": float(game.money) if game != null else 0.0,
	}


func _default_anchor(data: BuildingData, rot: int) -> Vector2i:
	var fp := data.footprint_cells(rot)
	var center_cell := grid.world_to_cell(Vector3(0.0, 0.0, 0.0))
	return center_cell - Vector2i(fp.x / 2, fp.y / 2)


func _find_valid_anchor(data: BuildingData, rot: int, preferred: Vector2i) -> Vector2i:
	## Cherche une case valide autour de l'ancre préférée (sans contrôle de fonds) pour
	## que le fantôme apparaisse directement au vert quand c'est possible.
	if bool(validator.validate(_make_context(data, preferred, rot, "", false)).get("valid", false)):
		return preferred
	for radius in range(1, 15):
		for dz in range(-radius, radius + 1):
			for dx in range(-radius, radius + 1):
				if maxi(absi(dx), absi(dz)) != radius:
					continue
				var cand := preferred + Vector2i(dx, dz)
				if bool(validator.validate(_make_context(data, cand, rot, "", false)).get("valid", false)):
					return cand
	return preferred


func _rejection(reason: String, code: String) -> Dictionary:
	return {"valid": false, "reasons": [reason], "codes": [code]}


# ───────────────────────────── Visuels & enregistrements ─────────────────────────────

func _instantiate_visual(data: BuildingData, rotation_deg: int, footprint: Vector2i) -> Node3D:
	if not visual_factory.is_valid():
		return null
	var built = visual_factory.call(data, rotation_deg, footprint)
	if built is Node3D:
		return built as Node3D
	return null


func _attach_visual(visual: Node3D, uid: String, data: BuildingData, rect: Rect2i, rot: int, floor_y: float) -> bool:
	if visual == null or not is_instance_valid(visual) or objects_root == null:
		return false
	var center := grid.rect_to_world_center(rect)
	visual.position = Vector3(center.x, floor_y, center.z)
	visual.rotation_degrees = Vector3(0.0, float(posmod(rot, 360)), 0.0)
	visual.set_meta("placement_uid", uid)
	visual.set_meta("building_id", data.id)
	visual.name = "Placed_" + uid
	if visual.get_parent() != null:
		visual.get_parent().remove_child(visual)
	objects_root.add_child(visual)
	return visual.get_parent() == objects_root


func _free_visual(visual: Node3D) -> void:
	if visual == null or not is_instance_valid(visual):
		return
	if visual.get_parent() != null:
		visual.get_parent().remove_child(visual)
	visual.queue_free()


func _visual_for(uid: String) -> Node3D:
	if objects_root == null:
		return null
	for ch in objects_root.get_children():
		if ch.is_queued_for_deletion():
			continue
		if str(ch.get_meta("placement_uid", "")) == uid and ch is Node3D:
			return ch as Node3D
	return null


func _visuals_by_uid() -> Dictionary:
	var out: Dictionary = {}
	if objects_root == null:
		return out
	for ch in objects_root.get_children():
		if ch.is_queued_for_deletion() or not (ch is Node3D):
			continue
		var uid := str(ch.get_meta("placement_uid", ""))
		if uid != "" and not out.has(uid):
			out[uid] = ch
	return out


func _record_data(rec: Dictionary) -> BuildingData:
	if rec.is_empty():
		return null
	var d = rec.get("data", null)
	if d is BuildingData:
		return d as BuildingData
	return BuildingCatalog.by_id(str(rec.get("building_id", "")))


func _record_meta(data: BuildingData, anchor: Vector2i, rot: int) -> Dictionary:
	return {
		"anchor": anchor, "rotation": posmod(rot, 360),
		"footprint": data.footprint_cells(rot),
		"expanded_cells": data.expanded_rect(anchor, rot, grid.cell_size),
		"access_cells": data.access_cells_for(anchor, rot),
		"min_distance_cells": data.min_distance_cells,
		"floor_y": _floor_y_at(anchor),
		"data": data,
	}


func _meta_from_record(rec: Dictionary) -> Dictionary:
	var data := _record_data(rec)
	var out := {"anchor": rec.get("anchor", Vector2i.ZERO), "rotation": int(rec.get("rotation", 0)), "footprint": rec.get("footprint", Vector2i.ONE)}
	for key in ["expanded_cells", "access_cells", "min_distance_cells", "floor_y", "data"]:
		if rec.has(key):
			out[key] = rec[key]
	if data != null and not out.has("data"):
		out["data"] = data
	return out


func _floor_y_at(anchor: Vector2i) -> float:
	var cell := grid.get_cell(anchor) if grid != null else null
	return cell.floor_y if cell != null else 0.0


func _allocate_uid() -> String:
	while true:
		var uid := "obj_%d" % _next_uid
		_next_uid += 1
		if grid != null and grid.has_object(uid):
			continue
		if _find_game_record_index(uid) >= 0:
			continue
		return uid
	return ""


func _make_game_record(uid: String, data: BuildingData, anchor: Vector2i, rot: int) -> Dictionary:
	return {
		"uid": uid, "building_id": data.id,
		"cell_x": anchor.x, "cell_z": anchor.y,
		"rotation": posmod(rot, 360),
	}


func _find_game_record_index(uid: String) -> int:
	if game == null:
		return -1
	for i in game.placed_objects.size():
		var raw = game.placed_objects[i]
		if typeof(raw) == TYPE_DICTIONARY and str(raw.get("uid", "")) == uid:
			return i
	return -1


func _append_game_record(rec: Dictionary) -> void:
	if game != null:
		game.placed_objects.append(rec.duplicate())


func _update_game_record(uid: String, data: BuildingData, anchor: Vector2i, rot: int) -> void:
	if game == null:
		return
	var idx := _find_game_record_index(uid)
	if idx < 0:
		_append_game_record(_make_game_record(uid, data, anchor, rot))
		return
	var grec: Dictionary = game.placed_objects[idx]
	grec["building_id"] = data.id
	grec["cell_x"] = anchor.x
	grec["cell_z"] = anchor.y
	grec["rotation"] = posmod(rot, 360)


func _remove_game_record(uid: String) -> void:
	if game == null:
		return
	var idx := _find_game_record_index(uid)
	if idx >= 0:
		game.placed_objects.remove_at(idx)


func _charge_cost(cost: float) -> bool:
	if game == null or cost <= 0.0:
		return true
	var before := float(game.money)
	if before < cost:
		return false
	game._add_money_no_notify(-cost)
	return float(game.money) <= before - cost + 0.001


func _refund_cost(amount: float) -> void:
	if game != null and amount > 0.0:
		game._add_money_no_notify(amount)


func _rect_gap(a: Rect2i, b: Rect2i) -> int:
	var dx := maxi(maxi(a.position.x - (b.position.x + b.size.x), b.position.x - (a.position.x + a.size.x)), 0)
	var dz := maxi(maxi(a.position.y - (b.position.y + b.size.y), b.position.y - (a.position.y + a.size.y)), 0)
	return maxi(dx, dz)


func fmt_money(value: float) -> String:
	if game != null:
		return game.fmt_money(value)
	return "%.0f €" % value
