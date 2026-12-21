class_name PlacementValidator
extends RefCounted
## Chaîne de règles indépendantes et extensibles pour valider un placement.
## Chaque règle renvoie une chaîne vide (valide) ou une raison de refus.
## Le résultat global contient la liste complète des raisons et les codes des règles échouées.
## Aucun affichage ici : testable sans scène 3D.

const DEFAULT_RULES: Array[String] = [
	"config", "rotation", "zone", "occupancy", "obstacle", "overlap", "min_distance", "funds",
]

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
	add_rule("occupancy", Callable(self, "_check_occupancy"))
	add_rule("obstacle", Callable(self, "_check_obstacle"))
	add_rule("overlap", Callable(self, "_check_overlap"))
	add_rule("min_distance", Callable(self, "_check_min_distance"))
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
			var label := c.occupant_id
			var rec := g.get_object(c.occupant_id)
			if not rec.is_empty():
				var other: BuildingData = rec.get("data", null)
				if other != null:
					label = "%s (%s)" % [other.display_name, c.occupant_id]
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
		var other_name := str(uid)
		var other_data = rec.get("data", null)
		if other_data is BuildingData:
			other_name = "%s (%s)" % [(other_data as BuildingData).display_name, str(uid)]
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
			var other_name := str(uid)
			var other_data = rec.get("data", null)
			if other_data is BuildingData:
				other_name = "%s (%s)" % [(other_data as BuildingData).display_name, str(uid)]
			return "Distance minimale de %d case(s) non respectée avec %s (écart : %d case(s))." % [required, other_name, gap]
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
