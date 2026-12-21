class_name PlacementValidator
extends RefCounted
## Chaîne de règles indépendantes et extensibles pour valider un placement.
## Chaque règle renvoie une chaîne vide (valide) ou une raison de refus.
## Le résultat global contient la liste complète des raisons et les codes des règles échouées.
## Aucun affichage ici : testable sans scène 3D.

const DEFAULT_RULES: Array[String] = [
	"config", "rotation", "zone", "access", "occupancy", "obstacle", "overlap",
	"min_distance", "required_zone", "entry_distance", "connectivity", "funds",
]
const CARDINAL_DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]

var grid: GridManager
var _rules: Array[Dictionary] = []


func _init(p_grid: GridManager = null) -> void:
	if p_grid != null:
		setup_default_rules(p_grid)


func setup_default_rules(p_grid: GridManager) -> void:
	grid = p_grid
	_rules.clear()
	add_rule("config", Callable(self, "_check_config"))
	add_rule("rotation", Callable(self, "_check_rotation"))
	add_rule("zone", Callable(self, "_check_zone"))
	add_rule("access", Callable(self, "_check_access"))
	add_rule("occupancy", Callable(self, "_check_occupancy"))
	add_rule("obstacle", Callable(self, "_check_obstacle"))
	add_rule("overlap", Callable(self, "_check_overlap"))
	add_rule("min_distance", Callable(self, "_check_min_distance"))
	add_rule("required_zone", Callable(self, "_check_required_zone"))
	add_rule("entry_distance", Callable(self, "_check_entry_distance"))
	add_rule("connectivity", Callable(self, "_check_connectivity"))
	add_rule("funds", Callable(self, "_check_funds"))


func add_rule(rule_id: String, rule: Callable) -> void:
	## Ajoute une règle personnalisée : Callable(context: Dictionary) -> String ("" = valide).
	for existing in _rules:
		if str(existing.id) == rule_id:
			existing["check"] = rule
			return
	_rules.append({"id": rule_id, "check": rule})


func remove_rule(rule_id: String) -> void:
	for i in range(_rules.size() - 1, -1, -1):
		if str(_rules[i].id) == rule_id:
			_rules.remove_at(i)


func get_rule_ids() -> Array[String]:
	var out: Array[String] = []
	for entry in _rules:
		out.append(str(entry.id))
	return out


func validate(context: Dictionary) -> Dictionary:
	## Évalue toutes les règles dans l'ordre et cumule les raisons de refus.
	var reasons: Array[String] = []
	var codes: Array[String] = []
	for entry in _rules:
		var rule: Callable = entry.check
		if not rule.is_valid():
			continue
		var outcome = rule.call(context)
		var reason := ""
		if outcome is String:
			reason = outcome as String
		elif outcome is Dictionary:
			var d := outcome as Dictionary
			if not bool(d.get("valid", true)):
				reason = str(d.get("reason", "Règle non respectée."))
		elif outcome != null:
			reason = str(outcome)
		if reason.strip_edges() != "":
			reasons.append(reason)
			codes.append(str(entry.id))
	return {
		"valid": reasons.is_empty(),
		"reasons": reasons,
		"codes": codes,
		"building_id": str(context.get("data", {}).id) if context.get("data") is BuildingData else "",
		"anchor": context.get("cell", Vector2i.ZERO),
		"rotation": int(context.get("rotation", 0)),
	}


func _ctx_grid(context: Dictionary) -> GridManager:
	var g = context.get("grid", grid)
	if g is GridManager:
		return g as GridManager
	return grid


func _ctx_data(context: Dictionary) -> BuildingData:
	var d = context.get("data", null)
	if d is BuildingData:
		return d as BuildingData
	return null


func _ctx_rotation(context: Dictionary) -> int:
	return int(context.get("rotation", 0))


func _ctx_cell(context: Dictionary) -> Vector2i:
	var v = context.get("cell", Vector2i.ZERO)
	if v is Vector2i:
		return v as Vector2i
	return Vector2i(int(v.x), int(v.y))


func _ctx_ignore(context: Dictionary) -> String:
	return str(context.get("ignore_uid", ""))


# ───────────────────────────── Règles intégrées ─────────────────────────────

func _check_config(context: Dictionary) -> String:
	var g := _ctx_grid(context)
	if g == null:
		return "Grille de placement indisponible."
	var d := _ctx_data(context)
	if d == null:
		return "Type de bâtiment inconnu."
	if not d.is_valid_config():
		return "Configuration de bâtiment invalide (%s)." % (d.id if d.id != "" else "sans identifiant")
	return ""


func _check_rotation(context: Dictionary) -> String:
	var d := _ctx_data(context)
	var g := _ctx_grid(context)
	if d == null or g == null:
		return ""
	var rot := _ctx_rotation(context)
	if not d.is_quarter_turn(rot) or not d.allowed_rotations.has(d.normalized_rotation(rot)):
		return "Rotation %d° non autorisée pour %s (rotations permises : %s)." % [rot, d.display_name, d.rotations_text()]
	var cell := _ctx_cell(context)
	var rect := d.footprint_rect(cell, rot)
	for coord in g.iter_coords(rect):
		var c := g.get_cell(coord)
		if c == null:
			continue
		if not c.allowed_rotations.has(d.normalized_rotation(rot)):
			return "Rotation %d° non autorisée sur la case (%d, %d)." % [rot, coord.x, coord.y]
	return ""


func _check_zone(context: Dictionary) -> String:
	var d := _ctx_data(context)
	var g := _ctx_grid(context)
	if d == null or g == null:
		return ""
	var rot := _ctx_rotation(context)
	var cell := _ctx_cell(context)
	var rect := d.footprint_rect(cell, rot)
	for coord in g.iter_coords(rect):
		var c := g.get_cell(coord)
		if c == null:
			return "L'empreinte sort de la zone constructible (case (%d, %d))." % [coord.x, coord.y]
		if c.zone_id == "":
			return "Case (%d, %d) hors zone constructible." % [coord.x, coord.y]
		if c.forbidden:
			return "Case (%d, %d) interdite à la construction." % [coord.x, coord.y]
		if c.state == GridManager.STATE_RESERVED and c.occupant_kind == GridManager.KIND_LOCKED:
			return "Zone verrouillée : %s." % c.zone_id
		if not d.allows_zone(c.zone_type):
			return "Zone incompatible : %s n'est pas constructible en zone %s (case (%d, %d))." % [d.display_name, c.zone_type, coord.x, coord.y]
	return ""


func _check_access(context: Dictionary) -> String:
	## Cellules d'accès définies dans BuildingData : elles restent libres, ne peuvent
	## être occupées par un autre bâtiment et aucune empreinte ne peut les recouvrir.
	## Les revendications du même objet (ignore_uid, déplacement) sont ignorées.
	var d := _ctx_data(context)
	var g := _ctx_grid(context)
	if d == null or g == null:
		return ""
	var rot := _ctx_rotation(context)
	var cell := _ctx_cell(context)
	var ignore := _ctx_ignore(context)
	var rect := d.footprint_rect(cell, rot)
	var access := d.access_cells_for(cell, rot)
	for coord in g.iter_coords(rect):
		var owner := g.access_cell_owner(coord, ignore)
		if owner != "":
			return "La case (%d, %d) est une cellule d'accès de %s et doit rester libre." % [coord.x, coord.y, _object_label(g.get_object(owner), owner)]
	for coord in access:
		var c := g.get_cell(coord)
		if c == null:
			return "Cellule d'accès (%d, %d) hors de la grille." % [coord.x, coord.y]
		if rect.has_point(coord):
			return "Cellule d'accès (%d, %d) à l'intérieur de l'empreinte de %s." % [coord.x, coord.y, d.display_name]
		var owner2 := g.access_cell_owner(coord, ignore)
		if owner2 != "":
			return "Cellule d'accès (%d, %d) déjà utilisée par %s." % [coord.x, coord.y, _object_label(g.get_object(owner2), owner2)]
		if c.zone_id == "":
			return "Cellule d'accès (%d, %d) hors zone constructible." % [coord.x, coord.y]
		if c.forbidden:
			return "Cellule d'accès (%d, %d) interdite à la construction." % [coord.x, coord.y]
		if c.state == GridManager.STATE_RESERVED and c.occupant_kind == GridManager.KIND_LOCKED:
			return "Cellule d'accès (%d, %d) dans la zone verrouillée %s." % [coord.x, coord.y, c.zone_id]
		if c.state == GridManager.STATE_RESERVED and c.occupant_kind == GridManager.KIND_OBSTACLE:
			return "Cellule d'accès (%d, %d) bloquée par un mur ou un obstacle." % [coord.x, coord.y]
		if c.state == GridManager.STATE_RESERVED:
			return "Cellule d'accès (%d, %d) réservée (%s)." % [coord.x, coord.y, c.occupant_id]
		if not d.allows_zone(c.zone_type):
			return "Cellule d'accès (%d, %d) en zone %s incompatible avec %s." % [coord.x, coord.y, c.zone_type, d.display_name]
		var footprint_zone := _zone_of_rect(g, rect)
		if footprint_zone != "" and c.zone_id != footprint_zone:
			return "Cellule d'accès (%d, %d) hors de la zone %s de %s." % [coord.x, coord.y, footprint_zone, d.display_name]
		if c.state == GridManager.STATE_OCCUPIED:
			if ignore != "" and c.occupant_id == ignore:
				# Ancienne empreinte du même objet, libérée lors du déplacement.
				continue
			return "Cellule d'accès (%d, %d) occupée par %s : elle doit rester libre." % [coord.x, coord.y, _object_label(g.get_object(c.occupant_id), c.occupant_id)]
		if c.state != GridManager.STATE_FREE:
			return "Cellule d'accès (%d, %d) non libre (%s)." % [coord.x, coord.y, c.state]
	return ""


func _check_occupancy(context: Dictionary) -> String:
	var d := _ctx_data(context)
	var g := _ctx_grid(context)
	if d == null or g == null:
		return ""
	var rot := _ctx_rotation(context)
	var cell := _ctx_cell(context)
	var ignore := _ctx_ignore(context)
	var rect := d.footprint_rect(cell, rot)
	for coord in g.iter_coords(rect):
		var c := g.get_cell(coord)
		if c == null:
			continue
		if c.state == GridManager.STATE_OCCUPIED and c.occupant_id != ignore:
			var label := _object_label(g.get_object(c.occupant_id), c.occupant_id)
			return "Case (%d, %d) déjà occupée par %s." % [coord.x, coord.y, label]
		if c.state == GridManager.STATE_RESERVED and not [GridManager.KIND_LOCKED, GridManager.KIND_FORBIDDEN, GridManager.KIND_OBSTACLE].has(c.occupant_kind):
			return "Case (%d, %d) réservée (%s)." % [coord.x, coord.y, c.occupant_id]
	return ""


func _check_obstacle(context: Dictionary) -> String:
	var d := _ctx_data(context)
	var g := _ctx_grid(context)
	if d == null or g == null:
		return ""
	var rot := _ctx_rotation(context)
	var cell := _ctx_cell(context)
	var expanded := d.expanded_rect(cell, rot, g.cell_size)
	var obs := g.obstacle_at_rect(expanded)
	if not obs.is_empty():
		return "L'empreinte (marge de sécurité comprise) traverse un mur ou un obstacle : %s." % str(obs.get("source", obs.get("id", "obstacle")))
	return ""


func _check_overlap(context: Dictionary) -> String:
	var d := _ctx_data(context)
	var g := _ctx_grid(context)
	if d == null or g == null:
		return ""
	var rot := _ctx_rotation(context)
	var cell := _ctx_cell(context)
	var ignore := _ctx_ignore(context)
	var base := d.footprint_rect(cell, rot)
	var expanded := d.expanded_rect(cell, rot, g.cell_size)
	var objects := g.get_objects()
	for uid in objects.keys():
		if str(uid) == ignore:
			continue
		var rec: Dictionary = objects[uid]
		var other_cells: Rect2i = rec.cells
		var other_expanded: Rect2i = rec.get("expanded_cells", other_cells)
		if not expanded.intersects(other_cells) and not base.intersects(other_cells) and not expanded.intersects(other_expanded):
			continue
		var other_name := _object_label(rec, str(uid))
		if base.intersects(other_cells):
			return "Chevauchement avec un autre bâtiment : %s." % other_name
		return "Chevauchement par la marge de sécurité avec : %s." % other_name
	return ""


func _check_min_distance(context: Dictionary) -> String:
	var d := _ctx_data(context)
	var g := _ctx_grid(context)
	if d == null or g == null or d.min_distance_cells <= 0:
		return ""
	var rot := _ctx_rotation(context)
	var cell := _ctx_cell(context)
	var ignore := _ctx_ignore(context)
	var base := d.footprint_rect(cell, rot)
	var objects := g.get_objects()
	for uid in objects.keys():
		if str(uid) == ignore:
			continue
		var rec: Dictionary = objects[uid]
		var other_cells: Rect2i = rec.cells
		var required := maxi(d.min_distance_cells, int(rec.get("min_distance_cells", 0)))
		var gap := _rect_gap(base, other_cells)
		if gap < required:
			var other_name := _object_label(rec, str(uid))
			return "Distance minimale de %d case(s) non respectée avec %s (écart : %d case(s))." % [required, other_name, gap]
	return ""


func _check_required_zone(context: Dictionary) -> String:
	## Contrainte de zone par objet (ex. caisse réservée à l'accueil), lue dans BuildingData.
	var d := _ctx_data(context)
	var g := _ctx_grid(context)
	if d == null or g == null or d.required_zone_ids.is_empty():
		return ""
	var rot := _ctx_rotation(context)
	var cell := _ctx_cell(context)
	var zones_expected := ", ".join(d.required_zone_ids)
	var rect := d.footprint_rect(cell, rot)
	for coord in g.iter_coords(rect):
		var c := g.get_cell(coord)
		if c == null or c.zone_id == "":
			continue
		if not d.allows_zone_id(c.zone_id):
			return "Zone incompatible : %s doit être placé en zone %s (case (%d, %d) en zone %s)." % [d.display_name, zones_expected, coord.x, coord.y, c.zone_id]
	for coord in d.access_cells_for(cell, rot):
		var c2 := g.get_cell(coord)
		if c2 == null or c2.zone_id == "":
			continue
		if not d.allows_zone_id(c2.zone_id):
			return "Zone incompatible : la cellule d'accès (%d, %d) de %s est en zone %s (attendu : %s)." % [coord.x, coord.y, d.display_name, c2.zone_id, zones_expected]
	return ""


func _check_entry_distance(context: Dictionary) -> String:
	## Contrainte de proximité de l'entrée (ex. caisse proche de l'entrée), lue dans
	## BuildingData et comparée au point d'entrée de la zone enregistré dans GridManager.
	var d := _ctx_data(context)
	var g := _ctx_grid(context)
	if d == null or g == null or d.max_distance_from_entry_cells <= 0:
		return ""
	var rot := _ctx_rotation(context)
	var cell := _ctx_cell(context)
	var rect := d.footprint_rect(cell, rot)
	var zone_id := _zone_of_rect(g, rect)
	if zone_id == "":
		return ""
	var entry := g.get_zone_entry_cell(zone_id)
	if entry.x < 0 or entry.y < 0:
		return "Entrée de zone introuvable : impossible de vérifier la distance maximale de %s (zone %s)." % [d.display_name, zone_id]
	var best := 1 << 30
	for coord in g.iter_coords(rect):
		var dist := absi(coord.x - entry.x) + absi(coord.y - entry.y)
		if dist < best:
			best = dist
	if best > d.max_distance_from_entry_cells:
		return "Trop loin de l'entrée : %s doit être à %d case(s) maximum de l'entrée de %s (distance %d)." % [d.display_name, d.max_distance_from_entry_cells, zone_id, best]
	return ""


func _check_connectivity(context: Dictionary) -> String:
	## Test de connectivité sur la grille après placement simulé : dans la zone de
	## l'objet, l'entrée, les ancrages fixes (comptoir, établis actifs) et les cellules
	## d'accès des objets (étagères, zone d'attente, caisse, kiosque) doivent rester
	## accessibles les uns depuis les autres. Un placement qui coupe le chemin est
	## refusé avec la raison « bloque le passage ».
	var d := _ctx_data(context)
	var g := _ctx_grid(context)
	if d == null or g == null:
		return ""
	var rot := _ctx_rotation(context)
	var cell := _ctx_cell(context)
	var rect := d.footprint_rect(cell, rot)
	var cand_access := d.access_cells_for(cell, rot)
	var zone_id := _zone_of_rect(g, rect)
	if zone_id == "":
		return ""
	return _zone_connectivity_failure(g, zone_id, rect, _ctx_ignore(context), cand_access, d.display_name)


func check_network_connectivity(g: GridManager) -> Array[Dictionary]:
	## Contrôle réseau sans objet candidat (utilisé par le scan) : chaque zone
	## débloquée possédant des ancrages doit garder entrée, ancrages fixes et
	## cellules d'accès reliés. Une zone sans ancrage enregistré est ignorée.
	var failures: Array[Dictionary] = []
	if g == null:
		return failures
	var empty_access: Array[Vector2i] = []
	for zid in g.get_zone_ids():
		if not g.is_zone_unlocked(zid):
			continue
		var reason := _zone_connectivity_failure(g, zid, Rect2i(), "", empty_access, "")
		if reason != "":
			failures.append({"zone_id": zid, "reason": reason, "code": "connectivity"})
	return failures


func _zone_connectivity_failure(g: GridManager, zone_id: String, rect: Rect2i, ignore: String, cand_access: Array[Vector2i], cand_label: String) -> String:
	var anchors: Array[Dictionary] = []
	for entry in g.get_service_anchors():
		if str(entry.get("zone_id", "")) != zone_id:
			continue
		anchors.append({
			"label": str(entry.get("label", entry.get("id", "ancrage"))),
			"kind": str(entry.get("kind", "service")),
			"cells": entry.get("cells", []),
			"contact": _footprint_contact_cells(entry.get("footprint", Rect2i())),
		})
	var objects := g.get_objects()
	for uid_key in objects.keys():
		var uid := str(uid_key)
		if uid == ignore:
			continue
		var rec: Dictionary = objects[uid_key]
		var rec_cells: Rect2i = rec.get("cells", Rect2i())
		if _zone_of_rect(g, rec_cells) != zone_id:
			continue
		var access := g.get_access_cells(uid)
		if access.is_empty():
			var od := _record_data(rec)
			if od != null and od.has_access_cells():
				access = od.access_cells_for(rec_cells.position, int(rec.get("rotation", 0)))
		if access.is_empty():
			continue
		anchors.append({
			"label": _object_label(rec, uid),
			"kind": "object",
			"cells": access,
			"contact": [],
		})
	if not cand_access.is_empty() and cand_label != "":
		anchors.append({
			"label": cand_label,
			"kind": "object",
			"cells": cand_access,
			"contact": [],
		})
	if anchors.is_empty():
		return ""
	# L'entrée de zone sert de référence ; sinon le premier ancrage disponible.
	var ref_index := 0
	for i in anchors.size():
		if str(anchors[i].get("kind", "")) == "entry":
			ref_index = i
			break
	var start_cells := _anchor_candidate_cells(anchors[ref_index])
	var start := Vector2i(-1, -1)
	for coord in start_cells:
		if _is_walkable_after(g, coord, zone_id, rect, ignore):
			start = coord
			break
	if start.x < 0:
		return "Le placement bloque le passage : %s ne serait plus accessible dans la zone %s." % [str(anchors[ref_index].get("label", "entrée")), zone_id]
	var reachable := _flood_fill(g, zone_id, start, rect, ignore)
	for a in anchors:
		var anchor_cells := _anchor_candidate_cells(a)
		var reachable_count := 0
		for coord in anchor_cells:
			if reachable.has(coord):
				reachable_count += 1
		var kind := str(a.get("kind", "service"))
		var label := str(a.get("label", "ancrage"))
		if kind == "service":
			# Un ancrage solide (comptoir, établi) reste accessible s'il garde au moins
			# une case de contact libre reliée au réseau.
			if anchor_cells.is_empty() or reachable_count == 0:
				return "Le placement bloque le passage : %s ne serait plus accessible dans la zone %s." % [label, zone_id]
		else:
			# Entrée et cellules d'accès : toutes doivent rester libres et reliées.
			if anchor_cells.is_empty() or reachable_count < anchor_cells.size():
				return "Le placement bloque le passage : %s ne serait plus accessible dans la zone %s." % [label, zone_id]
	return ""


func _check_funds(context: Dictionary) -> String:
	if not bool(context.get("check_funds", true)):
		return ""
	var d := _ctx_data(context)
	if d == null or d.cost <= 0.0:
		return ""
	var available = context.get("money", null)
	if available == null:
		return "Budget indisponible pour payer %s." % d.display_name
	if float(available) < d.cost:
		return "Fonds insuffisants : %s requis pour %s." % [_fmt_money(d.cost), d.display_name]
	return ""


# ───────────────────────────── Connectivité : utilitaires ─────────────────────────────

func _anchor_candidate_cells(anchor: Dictionary) -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var cells = anchor.get("cells", [])
	if cells is Array and not (cells as Array).is_empty():
		for c in cells:
			if c is Vector2i:
				out.append(c as Vector2i)
		return out
	var contact = anchor.get("contact", [])
	if contact is Array:
		for c in contact:
			if c is Vector2i:
				out.append(c as Vector2i)
	return out


func _footprint_contact_cells(rect: Rect2i) -> Array[Vector2i]:
	## Cases libres adjacentes (4 voisins) autour d'une empreinte solide.
	var out: Array[Vector2i] = []
	if rect.size.x <= 0 or rect.size.y <= 0:
		return out
	var seen: Dictionary = {}
	for x in range(rect.position.x, rect.end.x):
		for coord in [Vector2i(x, rect.position.y - 1), Vector2i(x, rect.end.y)]:
			if not seen.has(coord):
				seen[coord] = true
				out.append(coord)
	for z in range(rect.position.y, rect.end.y):
		for coord in [Vector2i(rect.position.x - 1, z), Vector2i(rect.end.x, z)]:
			if not seen.has(coord):
				seen[coord] = true
				out.append(coord)
	return out


func _is_walkable_after(g: GridManager, coord: Vector2i, zone_id: String, candidate_rect: Rect2i, ignore: String) -> bool:
	## État de marche simulé après placement : l'empreinte candidate bloque, les
	## obstacles/verrouillées/occupées bloquent, l'ancienne empreinte de l'objet
	## déplacé (ignore) est considérée libérée.
	if candidate_rect.has_point(coord):
		return false
	var cell := g.get_cell(coord)
	if cell == null or cell.zone_id != zone_id or cell.forbidden:
		return false
	if cell.state == GridManager.STATE_FREE:
		return true
	if ignore != "" and cell.state == GridManager.STATE_OCCUPIED and cell.occupant_id == ignore:
		return true
	return false


func _flood_fill(g: GridManager, zone_id: String, start: Vector2i, candidate_rect: Rect2i, ignore: String) -> Dictionary:
	var seen: Dictionary = {start: true}
	var queue: Array[Vector2i] = [start]
	var head := 0
	while head < queue.size():
		var cur := queue[head]
		head += 1
		for dir in CARDINAL_DIRS:
			var nb := cur + dir
			if seen.has(nb):
				continue
			if not _is_walkable_after(g, nb, zone_id, candidate_rect, ignore):
				continue
			seen[nb] = true
			queue.append(nb)
	return seen


func _zone_of_rect(g: GridManager, rect: Rect2i) -> String:
	for coord in g.iter_coords(rect):
		var c := g.get_cell(coord)
		if c != null and c.zone_id != "":
			return c.zone_id
	return ""


func _record_data(rec: Dictionary) -> BuildingData:
	if rec.is_empty():
		return null
	var d = rec.get("data", null)
	if d is BuildingData:
		return d as BuildingData
	return BuildingCatalog.by_id(str(rec.get("building_id", "")))


func _object_label(rec: Dictionary, fallback: String) -> String:
	var data := _record_data(rec)
	if data != null:
		return "%s (%s)" % [data.display_name, fallback]
	return fallback


func _rect_gap(a: Rect2i, b: Rect2i) -> int:
	## Nombre de cases vides entre deux empreintes (0 = accolées ou chevauchantes).
	var dx := maxi(maxi(a.position.x - (b.position.x + b.size.x), b.position.x - (a.position.x + a.size.x)), 0)
	var dz := maxi(maxi(a.position.y - (b.position.y + b.size.y), b.position.y - (a.position.y + a.size.y)), 0)
	return maxi(dx, dz)


func _fmt_money(value: float) -> String:
	var n := int(round(value))
	var s := str(n)
	var out := ""
	while s.length() > 3:
		out = " " + s.right(3) + out
		s = s.left(s.length() - 3)
	return s + out + " €"
