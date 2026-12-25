extends "res://scripts/game_core.gd"
## Sauvegarde atomique, lecture, chargement et migration des anciennes parties vers la v3.
## Avant toute migration, une copie horodatée de la sauvegarde d'origine est créée.
## Si la conversion ou son écriture échoue, cette copie restaure le fichier d'origine.

var _migration_backup_path: String = ""
var _migration_source_path: String = ""
var _save_locked_for_failed_migration: bool = false
## Sauvegarde principale (ou .bak) illisible : aucune écriture tant que le joueur n'a pas choisi.
var _save_locked_for_unreadable_save: bool = false
var _save_recovery_kind: String = ""
var _unreadable_save_copy_path: String = ""

func _abs(path: String) -> String:
	return ProjectSettings.globalize_path(path)

func _is_save_artifact(fname: String, base: String) -> bool:
	## Fichiers appartenant à la sauvegarde courante (secours, temporaires, copies de migration).
	if fname == base:
		return true
	if not fname.begins_with(base + "."):
		return false
	var rest := fname.substr(base.length())
	if rest in [".bak", ".tmp", ".bak.tmp", ".restore.tmp", ".restore.old"]:
		return true
	if rest.begins_with(".bak.restore.") or rest.begins_with(".tmp.restore."):
		return true
	return rest.contains(".migration-v") or rest.contains(".unreadable-")

func delete_save_files() -> void:
	var base := save_path.get_file()
	var dir_path := save_path.get_base_dir()
	var dir := DirAccess.open(dir_path)
	if dir != null:
		for fname in dir.get_files():
			if _is_save_artifact(fname, base):
				DirAccess.remove_absolute(_abs(dir_path.path_join(fname)))
	else:
		for path in [save_path, save_path + ".bak", save_path + ".bak.tmp", save_path + ".tmp"]:
			if FileAccess.file_exists(path):
				DirAccess.remove_absolute(_abs(path))
	_migration_backup_path = ""
	_migration_source_path = ""
	_save_locked_for_failed_migration = false
	_save_locked_for_unreadable_save = false
	_save_recovery_kind = ""
	_unreadable_save_copy_path = ""

func get_migration_backups() -> Array:
	## Copies horodatées créées avant migration, de la plus ancienne à la plus récente.
	var out: Array = []
	var base := save_path.get_file()
	var dir := DirAccess.open(save_path.get_base_dir())
	if dir == null:
		return out
	for fname in dir.get_files():
		if fname.begins_with(base + ".") and fname.contains(".migration-v") and fname.ends_with(".bak"):
			out.append(save_path.get_base_dir().path_join(fname))
	out.sort()
	return out

func _create_migration_backup(source_path: String, source_version: int) -> String:
	## Copie exacte du fichier d'origine, nommée avec la version et l'heure locale.
	if not FileAccess.file_exists(source_path):
		return ""
	var stamp := _timestamp_for_backup()
	var dir_path := save_path.get_base_dir()
	var source_name := source_path.get_file()
	var backup_path := dir_path.path_join("%s.migration-v%d-%s.bak" % [source_name, source_version, stamp])
	var suffix := 2
	while FileAccess.file_exists(backup_path):
		backup_path = dir_path.path_join("%s.migration-v%d-%s-%d.bak" % [source_name, source_version, stamp, suffix])
		suffix += 1
	var backup_abs := _abs(backup_path)
	var tmp_abs := backup_abs + ".tmp"
	DirAccess.make_dir_recursive_absolute(backup_abs.get_base_dir())
	DirAccess.remove_absolute(tmp_abs)
	if DirAccess.copy_absolute(_abs(source_path), tmp_abs) != OK:
		DirAccess.remove_absolute(tmp_abs)
		push_warning("[Save] Copie horodatée avant migration impossible.")
		return ""
	if DirAccess.rename_absolute(tmp_abs, backup_abs) != OK:
		DirAccess.remove_absolute(tmp_abs)
		push_warning("[Save] Copie horodatée avant migration : renommage impossible.")
		return ""
	var source_bytes := FileAccess.get_file_as_bytes(source_path)
	if source_bytes.is_empty() or FileAccess.get_file_as_bytes(backup_path) != source_bytes:
		DirAccess.remove_absolute(backup_abs)
		push_warning("[Save] Copie horodatée avant migration invalide.")
		return ""
	return backup_path

func _timestamp_for_backup() -> String:
	var dt := Time.get_datetime_dict_from_system()
	return "%04d-%02d-%02dT%02d-%02d-%02d" % [int(dt.get("year", 0)), int(dt.get("month", 0)), int(dt.get("day", 0)), int(dt.get("hour", 0)), int(dt.get("minute", 0)), int(dt.get("second", 0))]

func _restore_save_from_backup(backup_path: String, target_path: String) -> bool:
	## Restaure le fichier cible via un fichier de staging ; l'ancien cible n'est retiré qu'après succès.
	if backup_path == "" or not FileAccess.file_exists(backup_path):
		return false
	var backup_abs := _abs(backup_path)
	var target_abs := _abs(target_path)
	var staged_abs := target_abs + ".restore.tmp"
	var old_abs := target_abs + ".restore.old"
	DirAccess.make_dir_recursive_absolute(target_abs.get_base_dir())
	DirAccess.remove_absolute(staged_abs)
	DirAccess.remove_absolute(old_abs)
	if DirAccess.copy_absolute(backup_abs, staged_abs) != OK:
		DirAccess.remove_absolute(staged_abs)
		push_warning("[Save] Copie de restauration impossible.")
		return false
	if FileAccess.get_file_as_bytes(staged_abs) != FileAccess.get_file_as_bytes(backup_abs):
		DirAccess.remove_absolute(staged_abs)
		push_warning("[Save] Copie de restauration invalide.")
		return false
	var had_target := FileAccess.file_exists(target_path)
	if had_target and DirAccess.rename_absolute(target_abs, old_abs) != OK:
		DirAccess.remove_absolute(staged_abs)
		push_warning("[Save] Restauration impossible : fichier cible verrouillé.")
		return false
	if DirAccess.rename_absolute(staged_abs, target_abs) != OK:
		DirAccess.remove_absolute(staged_abs)
		if had_target:
			DirAccess.rename_absolute(old_abs, target_abs)
		push_warning("[Save] Restauration de la sauvegarde d'origine impossible.")
		return false
	DirAccess.remove_absolute(old_abs)
	return FileAccess.get_file_as_bytes(target_path) == FileAccess.get_file_as_bytes(backup_path)

func _clear_loaded_state() -> void:
	_loaded_with_changes = false
	_init_fresh_state()
	last_offline_summary = {}
	_pending_offline_text = ""

func _lock_failed_migration() -> void:
	## Protège le fichier restauré : ni autosave ni fermeture ne peuvent l'écraser.
	_migration_backup_path = ""
	_migration_source_path = ""
	_save_locked_for_failed_migration = true
	_save_locked_for_unreadable_save = false
	_save_recovery_kind = ""
	_clear_loaded_state()

func _find_unreadable_copy(path: String, source_bytes: PackedByteArray) -> String:
	## Copie .unreadable déjà réalisée pour ce fichier (même contenu), pour ne pas la dupliquer.
	var dir_path := path.get_base_dir()
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return ""
	var prefix := path.get_file() + ".unreadable-"
	var matches: Array = []
	for fname in dir.get_files():
		if fname.begins_with(prefix) and fname.ends_with(".bak"):
			var candidate := dir_path.path_join(fname)
			if FileAccess.get_file_as_bytes(candidate) == source_bytes:
				matches.append(candidate)
	if matches.is_empty():
		return ""
	matches.sort()
	return str(matches[0])

func _preserve_unreadable_save_file(path: String) -> String:
	## Copie exacte d'un fichier illisible, horodatée et distincte des copies de migration.
	if not FileAccess.file_exists(path):
		return ""
	var source_bytes := FileAccess.get_file_as_bytes(path)
	var existing_copy := _find_unreadable_copy(path, source_bytes)
	if existing_copy != "":
		return existing_copy
	var stamp := _timestamp_for_backup()
	var target := "%s.unreadable-%s.bak" % [path, stamp]
	var suffix := 2
	while FileAccess.file_exists(target):
		target = "%s.unreadable-%s-%d.bak" % [path, stamp, suffix]
		suffix += 1
	var src_abs := _abs(path)
	var dst_abs := _abs(target)
	var tmp_abs := dst_abs + ".tmp"
	DirAccess.make_dir_recursive_absolute(dst_abs.get_base_dir())
	DirAccess.remove_absolute(tmp_abs)
	if DirAccess.copy_absolute(src_abs, tmp_abs) != OK:
		DirAccess.remove_absolute(tmp_abs)
		push_warning("[Save] Copie de la sauvegarde illisible impossible (%s)." % path)
		return ""
	if DirAccess.rename_absolute(tmp_abs, dst_abs) != OK:
		DirAccess.remove_absolute(tmp_abs)
		push_warning("[Save] Copie de la sauvegarde illisible : renommage impossible.")
		return ""
	if FileAccess.get_file_as_bytes(target) != source_bytes:
		DirAccess.remove_absolute(dst_abs)
		push_warning("[Save] Copie de la sauvegarde illisible invalide.")
		return ""
	return target

func _preserve_unreadable_backup_if_any() -> String:
	## Protège un .bak illisible avant son remplacement, même si la sauvegarde principale est saine.
	var bak_path := save_path + ".bak"
	if FileAccess.file_exists(bak_path) and _read_save_file(bak_path).is_empty():
		var copy_path := _preserve_unreadable_save_file(bak_path)
		if _unreadable_save_copy_path == "" and copy_path != "":
			_unreadable_save_copy_path = copy_path
		return copy_path
	return ""

func _preserve_unreadable_primary() -> String:
	## Conserve une copie des fichiers principaux illisibles avant toute réécriture éventuelle.
	var first_copy := ""
	for path in [save_path, save_path + ".bak"]:
		if FileAccess.file_exists(path) and _read_save_file(path).is_empty():
			var copy_path := _preserve_unreadable_save_file(path)
			if first_copy == "" and copy_path != "":
				first_copy = copy_path
	return first_copy

func _lock_unreadable_save(kind: String, preserved_path: String = "") -> void:
	_save_locked_for_unreadable_save = true
	_save_recovery_kind = kind
	if preserved_path != "":
		_unreadable_save_copy_path = preserved_path

func save_recovery_mode() -> String:
	## "backup" : copie de secours chargée en mémoire, à accepter ; "blocked" : aucune copie valide.
	if not _save_locked_for_unreadable_save:
		return ""
	return _save_recovery_kind

func has_failed_migration_lock() -> bool:
	return _save_locked_for_failed_migration

func is_save_suspended() -> bool:
	## Vrai quand un verrou de protection (migration échouée ou sauvegarde illisible) interdit l'écriture.
	return _save_locked_for_failed_migration or _save_locked_for_unreadable_save

func accept_save_recovery() -> bool:
	## Valide explicitement la copie de secours chargée : lève le verrou puis réécrit la sauvegarde.
	if not _save_locked_for_unreadable_save or _save_recovery_kind != "backup":
		return false
	_save_locked_for_unreadable_save = false
	_save_recovery_kind = ""
	var ok := flush_loaded_changes()
	if not ok:
		if not _save_locked_for_failed_migration:
			_save_locked_for_unreadable_save = true
			_save_recovery_kind = "backup"
		return false
	_loaded_with_changes = false
	_toast("Sauvegarde restaurée depuis la copie de secours.", "success")
	return true

func _restore_failed_migration_source(backup_path: String, source_path: String) -> bool:
	## Restaure l'original depuis la copie horodatée ; à défaut, depuis le .bak valide pour le fichier principal.
	if backup_path != "" and _restore_save_from_backup(backup_path, source_path):
		return true
	if source_path == save_path:
		var bak_path := save_path + ".bak"
		if FileAccess.file_exists(bak_path) and not _read_save_file(bak_path).is_empty():
			if _restore_save_from_backup(bak_path, save_path):
				push_warning("[Save] Migration échouée : sauvegarde d'origine restaurée depuis .bak.")
				return true
	return false

func _abort_failed_migration(backup_path: String, source_path: String) -> void:
	## Échec de conversion ou d'écriture : la sauvegarde d'origine est remise en place et protégée.
	var restored := _restore_failed_migration_source(backup_path, source_path)
	if restored:
		push_warning("[Save] Migration échouée : sauvegarde d'origine restaurée (%s)." % source_path)
	else:
		push_warning("[Save] Migration échouée : restauration impossible, copie conservée (%s)." % backup_path)
	_lock_failed_migration()

func _normalize_ops(raw_ops) -> Dictionary:
	## Règles canoniques des 5 compteurs ops : valeurs invalides ou absentes → valeurs par défaut.
	var normalized := _default_ops()
	if typeof(raw_ops) != TYPE_DICTIONARY:
		return normalized
	var o: Dictionary = raw_ops
	if _is_number_in_range(o.get("satisfaction"), 0.0, 1.0):
		normalized["satisfaction"] = float(o["satisfaction"])
	if _is_nonnegative_integer(o.get("reviews_received")):
		normalized["reviews_received"] = int(o["reviews_received"])
	if _is_nonnegative_integer(o.get("pending_warranty")):
		normalized["pending_warranty"] = int(o["pending_warranty"])
	if _is_finite_number(o.get("warranty_timer")) and float(o["warranty_timer"]) >= 0.0:
		normalized["warranty_timer"] = float(o["warranty_timer"])
	if o.has("review_history"):
		normalized["review_history"] = _sanitized_review_history(o.get("review_history"))
	return normalized

func _sanitized_review_history(raw_history) -> Array:
	## Historique d'avis borné (30 entrées) et champs normalisés en chaînes / note valide.
	var out: Array = []
	if typeof(raw_history) != TYPE_ARRAY:
		return out
	for entry in raw_history:
		if typeof(entry) != TYPE_DICTIONARY:
			continue
		var e: Dictionary = entry
		if not _is_number_in_range(e.get("rating"), 1.0, 5.0):
			continue
		var text = e.get("text", "")
		var category = e.get("category", "")
		var device_id = e.get("device_id", "")
		out.append({
			"rating": float(e.get("rating")),
			"text": str(text) if typeof(text) == TYPE_STRING else "",
			"category": str(category) if typeof(category) == TYPE_STRING else "",
			"device_id": str(device_id) if typeof(device_id) == TYPE_STRING else "",
		})
		if out.size() >= 30:
			break
	return out

func _build_save_data() -> Dictionary:
	var clean_ops := _normalize_ops(ops)
	var data := {
		"godot_port": true,
		"save_version": SAVE_VERSION,
		"saved_at": Time.get_unix_time_from_system(),
		"money": money, "reputation": reputation, "level": level_from_xp(xp), "xp": mini(xp, XP_FOR_MAX_LEVEL),
		"clients_served": clients_served, "repairs_completed": repairs_completed,
		"shop_level_index": shop_level_index, "cash_desk_level": cash_desk_level,
		"purchased_ids": purchased_ids.keys(),
		"completed_trainings": completed_trainings.keys(),
		"unlocked_rooms": unlocked_rooms.keys(),
		"room_items": _serialize_room_items(),
		"placed_objects": placed_objects.duplicate(true),
		"bench_levels": bench_levels.duplicate(true),
		"bench_staff": bench_staff.duplicate(true),
		"bench_jobs": bench_jobs.duplicate(true),
		"bench_completed": bench_completed.duplicate(true),
		"employees": employees.duplicate(true),
		"customers": customers.duplicate(true),
		"contracts_active": contracts_active.duplicate(true),
		"contracts_completed": contracts_completed.keys(),
		"daily_last_day": daily_last_day,
		"daily_streak": daily_streak,
		"day_income": day_income,
		"day_income_day": day_income_day,
		"delivery_level": delivery_level,
		"delivery_elapsed": delivery_elapsed,
		"weather": weather,
		"shop_seconds": shop_seconds,
		"auto_light": auto_light,
		"tutorial_done": tutorial_done,
		"time_of_day": time_of_day,
		"ops": clean_ops,
		"customer_counter": customer_counter,
		"job_counter": job_counter,
	}
	return data

func _repair_restore_target(target_abs: String) -> void:
	## Remet l'ancien fichier en place s'il a été déplacé en .restore.old et que la cible manque.
	if FileAccess.file_exists(target_abs):
		return
	var old_abs := target_abs + ".restore.old"
	if FileAccess.file_exists(old_abs):
		DirAccess.rename_absolute(old_abs, target_abs)

func _replace_file_atomic(tmp_abs: String, target_abs: String) -> bool:
	## Remplace target par tmp sans supprimer target avant succès.
	## L'ancien fichier est déplacé en .restore.old puis supprimé une fois le nouveau en place.
	if not FileAccess.file_exists(tmp_abs):
		return false
	var old_abs := target_abs + ".restore.old"
	DirAccess.remove_absolute(old_abs)
	var had_target := FileAccess.file_exists(target_abs)
	if had_target:
		if DirAccess.rename_absolute(target_abs, old_abs) != OK:
			push_warning("[Save] Remplacement atomique impossible : fichier cible verrouillé.")
			return false
	if DirAccess.rename_absolute(tmp_abs, target_abs) != OK:
		push_warning("[Save] Remplacement atomique impossible : renommage du nouveau fichier.")
		if had_target:
			_repair_restore_target(target_abs)
		return false
	if had_target:
		DirAccess.remove_absolute(old_abs)
	return true

func _rotate_main_to_backup(main_abs: String, bak_abs: String) -> bool:
	## Copie le principal courant vers .bak via un fichier de staging vérifié.
	var bak_tmp_abs := bak_abs + ".tmp"
	DirAccess.remove_absolute(bak_tmp_abs)
	if DirAccess.copy_absolute(main_abs, bak_tmp_abs) != OK:
		DirAccess.remove_absolute(bak_tmp_abs)
		push_warning("[Save] Copie de secours .bak impossible.")
		return false
	var main_bytes := FileAccess.get_file_as_bytes(main_abs)
	if main_bytes.is_empty() or FileAccess.get_file_as_bytes(bak_tmp_abs) != main_bytes:
		DirAccess.remove_absolute(bak_tmp_abs)
		push_warning("[Save] Copie de secours .bak invalide.")
		return false
	if not _replace_file_atomic(bak_tmp_abs, bak_abs):
		_repair_restore_target(bak_abs)
		DirAccess.remove_absolute(bak_tmp_abs)
		push_warning("[Save] Copie de secours .bak non remplacée.")
		return false
	return true

func save_game() -> bool:
	if c.is_empty() or is_save_suspended():
		return false
	_preserve_unreadable_backup_if_any()
	var json := JSON.stringify(_build_save_data(), "\t")
	var tmp_path := save_path + ".tmp"
	var tmp_abs := _abs(tmp_path)
	var main_abs := _abs(save_path)
	var bak_abs := _abs(save_path + ".bak")
	DirAccess.make_dir_recursive_absolute(main_abs.get_base_dir())
	var f := FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		push_warning("[Save] Impossible d'ouvrir le fichier temporaire : %s" % error_string(FileAccess.get_open_error()))
		return false
	f.store_string(json)
	var write_err := f.get_error()
	f.close()
	if write_err != OK:
		push_warning("[Save] Écriture du fichier temporaire incomplète : %s" % error_string(write_err))
		DirAccess.remove_absolute(tmp_abs)
		return false
	if _read_save_file(tmp_path).is_empty():
		push_warning("[Save] Fichier temporaire invalide, sauvegarde annulée.")
		DirAccess.remove_absolute(tmp_abs)
		return false
	var main_exists := FileAccess.file_exists(save_path)
	var main_data := _read_save_file(save_path) if main_exists else {}
	if not main_data.is_empty():
		# Seul un principal lisible devient le .bak : un principal illisible ne remplace pas un bon .bak.
		if not _rotate_main_to_backup(main_abs, bak_abs):
			DirAccess.remove_absolute(tmp_abs)
			push_warning("[Save] Rotation .bak impossible, sauvegarde annulée.")
			return false
	if not _replace_file_atomic(tmp_abs, main_abs):
		if FileAccess.file_exists(tmp_abs):
			DirAccess.remove_absolute(tmp_abs)
		_repair_restore_target(main_abs)
		if not FileAccess.file_exists(save_path) and FileAccess.file_exists(save_path + ".bak") and not _read_save_file(save_path + ".bak").is_empty():
			DirAccess.copy_absolute(bak_abs, main_abs)
		push_warning("[Save] Renommage impossible, sauvegarde annulée.")
		return false
	# La sauvegarde est écrite et vérifiée : la copie horodatée reste sur disque mais n'est plus active.
	_migration_backup_path = ""
	_migration_source_path = ""
	_loaded_with_changes = false
	return true

func flush_loaded_changes() -> bool:
	## Écrit les changements du chargement. Retourne true seulement si l'état est bien enregistré.
	if is_save_suspended():
		return false
	if _migration_backup_path == "":
		if not _loaded_with_changes:
			return true
		return save_game()
	var backup_path := _migration_backup_path
	var source_path := _migration_source_path
	if save_game():
		return true
	_abort_failed_migration(backup_path, source_path)
	return false

func _serialize_room_items() -> Dictionary:
	var out: Dictionary = {}
	for room_id in room_items.keys():
		out[room_id] = room_items[room_id].keys()
	return out

func _read_save_file(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	var content := f.get_as_text()
	f.close()
	var json := JSON.new()
	if json.parse(content) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}
	var parsed: Dictionary = json.data
	if not _is_valid_save_data(parsed):
		return {}
	return parsed

func _is_finite_number(value) -> bool:
	var t := typeof(value)
	return (t == TYPE_FLOAT or t == TYPE_INT) and is_finite(float(value))

func _is_nonnegative_integer(value) -> bool:
	if not _is_finite_number(value):
		return false
	var f := float(value)
	return f >= 0.0 and f == floorf(f)

func _is_number_in_range(value, lo: float, hi: float) -> bool:
	return _is_finite_number(value) and float(value) >= lo and float(value) <= hi

func _is_valid_review_entry(entry) -> bool:
	if typeof(entry) != TYPE_DICTIONARY:
		return false
	var e: Dictionary = entry
	if not _is_number_in_range(e.get("rating"), 1.0, 5.0):
		return false
	if typeof(e.get("text")) != TYPE_STRING:
		return false
	for key in ["category", "device_id"]:
		if e.has(key) and typeof(e.get(key)) != TYPE_STRING:
			return false
	return true

func _is_valid_ops(raw_ops) -> bool:
	## Compteurs d'avis et de garantie : types, bornes et historique d'avis cohérents.
	if typeof(raw_ops) != TYPE_DICTIONARY:
		return false
	var o: Dictionary = raw_ops
	if o.has("satisfaction") and not _is_number_in_range(o.get("satisfaction"), 0.0, 1.0):
		return false
	for key in ["reviews_received", "pending_warranty"]:
		if o.has(key) and not _is_nonnegative_integer(o.get(key)):
			return false
	if o.has("warranty_timer"):
		var timer = o.get("warranty_timer")
		if not _is_finite_number(timer) or float(timer) < 0.0:
			return false
	if o.has("review_history"):
		var history = o.get("review_history")
		if typeof(history) != TYPE_ARRAY:
			return false
		var entries: Array = history
		if entries.size() > 30:
			return false
		for entry in entries:
			if not _is_valid_review_entry(entry):
				return false
	return true

func _is_valid_save_data(parsed: Dictionary) -> bool:
	if not bool(parsed.get("godot_port", false)):
		return false
	var tier = parsed.get("delivery_level", 0)
	var elapsed = parsed.get("delivery_elapsed", 0.0)
	if not _is_nonnegative_integer(tier) or float(tier) >= GameContent.DELIVERY_TIERS.size():
		return false
	if not _is_finite_number(elapsed) or float(elapsed) < 0.0 or float(elapsed) >= TycoonEconomy.DELIVERY_INTERVAL:
		return false
	var raw_version = parsed.get("save_version")
	if not _is_nonnegative_integer(raw_version):
		return false
	var version := int(raw_version)
	if version <= 0 or version > SAVE_VERSION:
		return false
	for key in ["money", "reputation", "shop_level_index", "cash_desk_level"]:
		if not _is_finite_number(parsed.get(key)):
			return false
	for key in ["purchased_ids", "employees", "customers", "contracts_completed"]:
		if typeof(parsed.get(key)) != TYPE_ARRAY:
			return false
	for key in ["room_items", "bench_levels", "bench_staff", "bench_jobs", "bench_completed", "contracts_active"]:
		if typeof(parsed.get(key)) != TYPE_DICTIONARY:
			return false
	if parsed.has("ops") and not _is_valid_ops(parsed.get("ops")):
		return false
	var ri_check = parsed.get("room_items", {})
	for k in ri_check.keys():
		if typeof(ri_check[k]) != TYPE_ARRAY:
			return false
	for k in parsed.get("bench_levels", {}).keys():
		var lt: int = typeof(parsed.get("bench_levels", {})[k])
		if lt != TYPE_INT and lt != TYPE_FLOAT:
			return false
	for k in parsed.get("bench_staff", {}).keys():
		if typeof(parsed.get("bench_staff", {})[k]) != TYPE_STRING:
			return false
	for key in ["employees", "customers"]:
		for entry in parsed.get(key, []):
			if typeof(entry) != TYPE_DICTIONARY:
				return false
	for key in ["bench_jobs", "bench_completed"]:
		var jobs_check = parsed.get(key, {})
		for k in jobs_check.keys():
			if jobs_check[k] != null and typeof(jobs_check[k]) != TYPE_DICTIONARY:
				return false
	if parsed.has("placed_objects"):
		if typeof(parsed.get("placed_objects")) != TYPE_ARRAY:
			return false
		for placed_entry in parsed.get("placed_objects", []):
			if typeof(placed_entry) != TYPE_DICTIONARY:
				return false
			if typeof(placed_entry.get("uid")) != TYPE_STRING or typeof(placed_entry.get("building_id")) != TYPE_STRING:
				return false
			for placed_key in ["cell_x", "cell_z", "rotation"]:
				var pt: int = typeof(placed_entry.get(placed_key))
				if pt != TYPE_INT and pt != TYPE_FLOAT:
					return false
	return true

func load_game() -> bool:
	_loaded_with_changes = false
	_migration_backup_path = ""
	_migration_source_path = ""
	_save_locked_for_failed_migration = false
	_save_locked_for_unreadable_save = false
	_save_recovery_kind = ""
	_unreadable_save_copy_path = ""
	var source_path := save_path
	var main_exists := FileAccess.file_exists(save_path)
	var main_data := _read_save_file(save_path)
	var main_unreadable := main_exists and main_data.is_empty()
	var data: Dictionary = main_data
	var from_backup := false
	var unreadable_found := main_unreadable
	if data.is_empty():
		var bak_exists := FileAccess.file_exists(save_path + ".bak")
		var bak_data := _read_save_file(save_path + ".bak")
		if not bak_data.is_empty():
			data = bak_data
			push_warning("[Save] Sauvegarde principale illisible, restauration depuis .bak.")
			from_backup = true
			source_path = save_path + ".bak"
		elif bak_exists:
			unreadable_found = true
	if data.is_empty():
		var tmp_data := _read_save_file(save_path + ".tmp")
		if not tmp_data.is_empty():
			data = tmp_data
			push_warning("[Save] Sauvegarde principale et .bak illisibles, restauration depuis .tmp.")
			from_backup = true
			source_path = save_path + ".tmp"
	if data.is_empty():
		if unreadable_found:
			# Aucune copie valide : l'original est conservé et la sauvegarde reste verrouillée.
			var preserved_blocked := _preserve_unreadable_primary()
			_lock_unreadable_save("blocked", preserved_blocked)
		return false
	if main_unreadable:
		# Une copie de secours est chargée en mémoire, mais rien n'est réécrit sans accord explicite.
		var preserved_backup := _preserve_unreadable_primary()
		_lock_unreadable_save("backup", preserved_backup)
	else:
		# Principal sain : un .bak illisible est tout de même copié avant son futur remplacement.
		_preserve_unreadable_backup_if_any()
	if c.is_empty():
		c = GameContent.build_content()
	_init_fresh_state()
	last_offline_summary = {}
	_pending_offline_text = ""
	var saved_version := int(data.get("save_version", 2))
	var migrating := saved_version < SAVE_VERSION
	if migrating:
		var backup_path := _create_migration_backup(source_path, saved_version)
		if backup_path == "":
			push_warning("[Save] Migration annulée : copie horodatée impossible, original conservé.")
			_lock_failed_migration()
			return false
		_migration_backup_path = backup_path
		_migration_source_path = source_path
	if not _apply_loaded_data(data):
		if migrating:
			_abort_failed_migration(_migration_backup_path, _migration_source_path)
		else:
			_clear_loaded_state()
			if _save_locked_for_unreadable_save:
				_save_recovery_kind = "blocked"
		return false
	if migrating and not _migration_result_is_valid():
		_abort_failed_migration(_migration_backup_path, _migration_source_path)
		return false
	if from_backup:
		_loaded_with_changes = true
	return true

func _migration_result_is_valid() -> bool:
	## Vérifie que l'état converti produit bien une sauvegarde v3 valide avant de la déclarer réussie.
	if c.is_empty():
		return false
	var json := JSON.stringify(_build_save_data())
	var parsed = JSON.parse_string(json)
	if typeof(parsed) != TYPE_DICTIONARY:
		return false
	var verified: Dictionary = parsed
	return int(verified.get("save_version", 0)) == SAVE_VERSION and _is_valid_save_data(verified)

func _apply_loaded_data(data: Dictionary) -> bool:
	var saved_version := int(data.get("save_version", 2))
	if saved_version < SAVE_VERSION:
		# Migration v1/v2 → v3 : la sauvegarde sera réécrite au format simplifié.
		_loaded_with_changes = true
	var raw_daily_day = data.get("daily_last_day", -1)
	var raw_daily_streak = data.get("daily_streak", 0)
	daily_last_day = int(raw_daily_day) if (typeof(raw_daily_day) == TYPE_INT or typeof(raw_daily_day) == TYPE_FLOAT) else -1
	daily_streak = clampi(int(raw_daily_streak), 0, DAILY_REWARDS.size()) if (typeof(raw_daily_streak) == TYPE_INT or typeof(raw_daily_streak) == TYPE_FLOAT) else 0
	if daily_streak <= 0:
		daily_last_day = -1
	money = maxf(0.0, float(data.get("money", 750.0)))
	var raw_day_income = data.get("day_income", 0.0)
	day_income = float(raw_day_income) if (typeof(raw_day_income) == TYPE_INT or typeof(raw_day_income) == TYPE_FLOAT) and is_finite(float(raw_day_income)) else 0.0
	var raw_day_income_day = data.get("day_income_day", -1)
	var load_today := _today_number()
	day_income_day = int(raw_day_income_day) if (typeof(raw_day_income_day) == TYPE_INT or typeof(raw_day_income_day) == TYPE_FLOAT) else load_today
	if day_income_day != load_today:
		day_income = 0.0
		day_income_day = load_today
	reputation = TycoonEconomy.clamp_reputation(float(data.get("reputation", 10.0)))
	xp = clampi(int(data.get("xp", 0)), 0, XP_FOR_MAX_LEVEL)
	level = level_from_xp(xp)
	clients_served = maxi(0, int(data.get("clients_served", 0)))
	repairs_completed = maxi(0, int(data.get("repairs_completed", 0)))
	shop_level_index = clampi(int(data.get("shop_level_index", 0)), 0, c.shop_levels.size() - 1)
	cash_desk_level = clampi(int(data.get("cash_desk_level", 0)), 0, c.cash_desk_levels.size() - 1)
	# Achats et formations : les identifiants des anciens systèmes sont ramenés aux nouveaux.
	purchased_ids = {}
	for raw_id in data.get("purchased_ids", []):
		var mapped := _migrate_purchase_id(str(raw_id))
		if _is_valid_purchase_id(mapped):
			purchased_ids[mapped] = true
	completed_trainings = {}
	for raw_id in data.get("completed_trainings", []):
		var tid := _migrate_purchase_id(str(raw_id))
		if tid.begins_with("training_") and not _find_def(c.trainings, tid).is_empty():
			completed_trainings[tid] = true
			purchased_ids[tid] = true
	# Une formation retrouvée dans les achats (anciennes recherches converties) reste due.
	for pid in purchased_ids.keys():
		var p := str(pid)
		if p.begins_with("training_") and not _find_def(c.trainings, p).is_empty():
			completed_trainings[p] = true
	# Pièces et modules (un module installé reste acquis, sans niveau).
	# L'Accueil est toujours la pièce de base, même sur une ancienne sauvegarde.
	unlocked_rooms = {"reception": true}
	for raw_room in data.get("unlocked_rooms", []):
		if not room_def(str(raw_room)).is_empty():
			unlocked_rooms[str(raw_room)] = true
	# Les anciennes parties pouvaient acheter un Bureau entièrement isolé.
	# Ouvrir seulement les salles manquantes sur le chemin existant, sans
	# facturer de travaux ni accorder leurs modules ou leurs récompenses.
	if unlocked_rooms.has("office") and not unlocked_rooms.has("break_room"):
		if not unlocked_rooms.has("showroom"):
			unlocked_rooms["showroom"] = true
			_loaded_with_changes = true
		if not unlocked_rooms.has("storage") and not unlocked_rooms.has("premium_lab"):
			unlocked_rooms["storage"] = true
			_loaded_with_changes = true
	room_items = {}
	var saved_room_items = data.get("room_items", {})
	if typeof(saved_room_items) == TYPE_DICTIONARY:
		for room_id in saved_room_items.keys():
			var rid := str(room_id)
			if room_def(rid).is_empty():
				continue
			var items_set: Dictionary = {}
			for item_id in saved_room_items[room_id]:
				if not room_item_def(rid, str(item_id)).is_empty():
					items_set[str(item_id)] = true
			room_items[rid] = items_set
	if not room_items.has("reception"):
		room_items["reception"] = {}
	# L'établi fixe de l'Atelier n'existe qu'une fois l'Atelier construit.
	if unlocked_rooms.has("main_workshop"):
		if not room_items.has("main_workshop"):
			room_items["main_workshop"] = {}
		room_items["main_workshop"]["workbench"] = true
	elif room_items.has("main_workshop"):
		room_items["main_workshop"].erase("workbench")
	# Établis : anciens paliers ramenés sur les 3 paliers actuels.
	bench_levels = {}
	var saved_benches = data.get("bench_levels", {})
	if typeof(saved_benches) == TYPE_DICTIONARY:
		for bench_id in saved_benches.keys():
			var bid := str(bench_id)
			if slot_def(bid).is_empty():
				continue
			bench_levels[bid] = clampi(int(saved_benches[bench_id]), 0, c.bench_tiers.size() - 1)
	if not bench_levels.has("bench_1"):
		bench_levels["bench_1"] = 0
	var ordered_benches: Dictionary = {}
	for slot in c.bench_slots:
		if bench_levels.has(slot.id):
			ordered_benches[str(slot.id)] = bench_levels[slot.id]
	for bid in bench_levels.keys():
		if not ordered_benches.has(bid):
			ordered_benches[bid] = bench_levels[bid]
	bench_levels = ordered_benches
	bench_staff = {}
	bench_jobs = {}
	bench_completed = {}
	var saved_staff = data.get("bench_staff", {})
	var saved_jobs = data.get("bench_jobs", {})
	var saved_completed = data.get("bench_completed", {})
	for bid in bench_levels.keys():
		bench_staff[bid] = str(saved_staff.get(bid, "")) if typeof(saved_staff) == TYPE_DICTIONARY else ""
		bench_jobs[bid] = saved_jobs.get(bid, null) if typeof(saved_jobs) == TYPE_DICTIONARY else null
		bench_completed[bid] = saved_completed.get(bid, null) if typeof(saved_completed) == TYPE_DICTIONARY else null
	# Employés : rôles migrés vers les grades fixes, statistiques recalculées depuis le contenu.
	employees = []
	for raw in data.get("employees", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var eid := str(raw.get("id", ""))
		if eid == "" or eid == FREE_AGENT:
			continue
		var mapped_role := _migrate_role_id(str(raw.get("role_id", "")))
		var is_cashier := str(raw.get("role_type", "technician")) == "cashier" or not _find_def(c.cashier_roles, mapped_role).is_empty()
		var role_list: Array = c.cashier_roles if is_cashier else c.tech_roles
		var role := _find_def(role_list, mapped_role)
		if role.is_empty():
			role = _base_role(role_list)
		var unique_id := eid
		var suffix := 1
		while not employee_by_id(unique_id).is_empty() or unique_id == FREE_AGENT:
			unique_id = "%s_m%d" % [eid, suffix]
			suffix += 1
		employees.append({
			"id": unique_id,
			"role_id": str(role.id),
			"role_type": "cashier" if is_cashier else "technician",
			"name": str(role.name),
			"daily_wage": float(role.wage),
			"speed": float(role.intake_speed) if is_cashier else float(role.speed),
			"quality": 1.0 if is_cashier else float(role.quality),
			"assigned_bench": str(raw.get("assigned_bench", "")),
		})
	# Clients en cours : profils migrés vers les 3 segments actuels.
	customers = []
	for raw in data.get("customers", []):
		if typeof(raw) != TYPE_DICTIONARY:
			continue
		var cust: Dictionary = raw.duplicate(true)
		if str(cust.get("id", "")) == "":
			continue
		cust["name"] = str(cust.get("name", "Client"))
		cust["female"] = bool(cust.get("female", false))
		cust["max_patience"] = max(1.0, float(cust.get("max_patience", 60.0)))
		cust["patience"] = clampf(float(cust.get("patience", cust.max_patience)), 0.0, float(cust.max_patience))
		cust["satisfaction"] = float(cust.get("satisfaction", 1.0))
		cust["segment_id"] = _migrate_segment_id(str(cust.get("segment_id", "segment_individuals")))
		var seg := _find_def(c.segments, str(cust.segment_id))
		if seg.is_empty():
			seg = c.segments[0]
		cust["budget"] = float(seg.budget)
		cust["patience_mult"] = float(seg.patience)
		cust["rep_mult"] = float(seg.rep_mult)
		cust.erase("need_id")
		cust.erase("level")
		clamp_segment_stats(cust)
		if typeof(cust.get("device_ids")) != TYPE_ARRAY:
			cust["device_ids"] = []
		if typeof(cust.get("place")) != TYPE_DICTIONARY:
			cust["place"] = {}
		cust["is_in_intake"] = false
		cust["intake_complete"] = bool(cust.get("intake_complete", false))
		cust["checkout_pending"] = bool(cust.get("checkout_pending", false))
		cust["arrived"] = bool(cust.get("arrived", true))
		cust["arrival_timer"] = 1.0 if not bool(cust.arrived) else 0.0
		cust["checkout_ready"] = false
		cust["checkout_timer"] = 1.2 if bool(cust.checkout_pending) else 0.0
		customers.append(cust)
	customer_counter = maxi(int(data.get("customer_counter", 0)), customers.size())
	for cust in customers:
		var c_suffix := str(cust.id).replace("cust_", "")
		if c_suffix.is_valid_int():
			customer_counter = maxi(customer_counter, int(c_suffix))
	job_counter = maxi(0, int(data.get("job_counter", 0)))
	for bid in bench_jobs.keys():
		for j in [bench_jobs[bid], bench_completed.get(bid)]:
			if typeof(j) == TYPE_DICTIONARY:
				var jid := str(j.get("job_id", ""))
				if jid.begins_with("job_") and jid.substr(4).is_valid_int():
					job_counter = maxi(job_counter, int(jid.substr(4)))
	# Contrats (seule mission).
	contracts_completed = {}
	for raw_id in data.get("contracts_completed", []):
		var cid_done := str(raw_id)
		if not contract_by_id(cid_done).is_empty():
			contracts_completed[cid_done] = true
			purchased_ids[cid_done] = true
	contracts_active = {}
	var saved_active = data.get("contracts_active", {})
	if typeof(saved_active) == TYPE_DICTIONARY:
		for cid in saved_active.keys():
			var cid_s := str(cid)
			var def: Dictionary = contract_by_id(cid_s)
			if def.is_empty() or contracts_completed.has(cid_s):
				continue
			var raw_state = saved_active[cid]
			if typeof(raw_state) != TYPE_DICTIONARY:
				continue
			contracts_active[cid_s] = {
				"remaining": maxf(1.0, float(raw_state.get("remaining", def.time))),
				"progress": clampi(int(raw_state.get("progress", 0)), 0, int(def.required)),
			}
	# Opérations : seuls les 5 compteurs actuels sont conservés, bornés et nettoyés.
	ops = _normalize_ops(data.get("ops", {}))
	var saved_weather := str(data.get("weather", ""))
	if GameContent.weather_ids().has(saved_weather):
		weather = saved_weather
	else:
		# Sauvegardes antérieures : ancien masque cumulable pluie / brouillard / orage.
		weather = GameContent.weather_from_legacy_mask(int(data.get("weather_mask", 0)))
	if unlocked_rooms.has("delivery_zone"):
		delivery_level = int(data.get("delivery_level", 0))
		delivery_elapsed = float(data.get("delivery_elapsed", 0.0))
	else:
		delivery_level = 0
		delivery_elapsed = 0.0
	var elapsed = data.get("shop_seconds", SHOP_OPENING_TIME)
	shop_seconds = float(elapsed) if typeof(elapsed) in [TYPE_FLOAT, TYPE_INT] and is_finite(float(elapsed)) and float(elapsed) >= 0.0 and float(elapsed) < 1e12 else SHOP_OPENING_TIME
	_recent_repairs.clear()
	tutorial_done = data.get("tutorial_done", true) != false
	var tod := str(data.get("time_of_day", "day"))
	auto_light = data.get("auto_light", tod == "day") == true
	time_of_day = _shop_light() if auto_light else (tod if tod in ["day", "dusk", "night"] else "day")
	placed_objects = []
	var saved_placed = data.get("placed_objects", [])
	if typeof(saved_placed) == TYPE_ARRAY:
		var seen_placed: Dictionary = {}
		for raw_placed in saved_placed:
			if typeof(raw_placed) != TYPE_DICTIONARY:
				continue
			var p_uid := str(raw_placed.get("uid", ""))
			var p_bid := str(raw_placed.get("building_id", ""))
			if p_uid == "" or p_bid == "" or seen_placed.has(p_uid):
				continue
			seen_placed[p_uid] = true
			placed_objects.append({
				"uid": p_uid, "building_id": p_bid,
				"cell_x": int(raw_placed.get("cell_x", 0)), "cell_z": int(raw_placed.get("cell_z", 0)),
				"rotation": posmod(int(raw_placed.get("rotation", 0)), 360),
			})
	_normalize_customer_places()
	ensure_all_techs_assigned()
	_cleanup_loaded_jobs()
	_promote_queue_customers()
	intakes = []
	checkouts = []
	worker_at_counter = {}
	customer_at_counter = {}
	bench_present = {}
	if apply_offline_progress(float(data.get("saved_at", 0.0))):
		_loaded_with_changes = true
	return true

func _migrate_role_id(role_id: String) -> String:
	var map := {
		"tech_intern": "tech_apprentice",
		"tech_regular": "tech_technician", "tech_junior": "tech_technician",
		"tech_senior": "tech_expert",
		"cashier_starter": "cashier_host",
		"cashier_regular": "cashier_receptionist", "cashier_senior": "cashier_receptionist",
	}
	return str(map.get(role_id, role_id))

func _migrate_segment_id(segment_id: String) -> String:
	if segment_id == "segment_gamers":
		return "segment_gamers"
	if ["segment_business", "segment_admin", "segment_hospitals", "segment_schools", "segment_influencers"].has(segment_id):
		return "segment_business"
	return "segment_individuals"

func _is_valid_purchase_id(id: String) -> bool:
	if id == "":
		return false
	for key in ["trainings", "tools", "shop_levels", "cash_desk_levels", "bench_tiers", "bench_slots", "contracts"]:
		if not _find_def(c[key], id).is_empty():
			return true
	return false

func _migrate_purchase_id(id: String) -> String:
	## Anciens identifiants (formations, outils, machines, recherches) → nouveaux.
	var map := {
		"training_android": "training_android",
		"training_apple": "training_tablette", "training_console": "training_console", "training_pc": "training_pc",
		"training_soldering": "tool_soldering", "training_diagnostic": "tool_microscope",
		"training_tv": "tool_screen_lab", "training_drone": "tool_micro_lab", "training_watch": "tool_micro_lab",
		"tool_screwdriver": "tool_screwdriver", "tool_precision": "tool_multimeter",
		"tool_multimeter": "tool_multimeter", "tool_thermal": "tool_soldering", "tool_soldering": "tool_soldering",
		"tool_microscope": "tool_microscope", "tool_bga": "tool_microscope", "tool_laser": "tool_screen_lab",
		"tool_3dprinter": "tool_micro_lab",
		"machine_cleaning": "tool_multimeter", "machine_battery": "tool_soldering", "machine_calibration": "tool_screen_lab",
		"machine_data_recovery": "tool_microscope", "machine_screen_test": "tool_screen_lab", "machine_robot": "tool_micro_lab",
		"research_soldering_tech": "tool_microscope", "research_diagnostic_ai": "tool_microscope",
		"research_materials": "tool_microscope", "research_console_architecture": "training_console",
		"research_data_recovery": "training_pc", "research_wireless": "tool_micro_lab",
		"research_ai_diagnostics": "tool_microscope", "research_nanotech": "tool_micro_lab",
	}
	return str(map.get(id, id))

# ───────────────────────────── Contrat avec la simulation (modules game_contracts.gd, game_clients.gd, game_reception.gd et game.gd) ─────────────────────────────
# Déclaré ici pour que load_game appelle ces méthodes directement, sans call() dynamique.

func employee_by_id(_id: String) -> Dictionary:
	return {}

func room_def(_room_id: String) -> Dictionary:
	return {}

func room_item_def(_room_id: String, _item_id: String) -> Dictionary:
	return {}

func slot_def(_bench_id: String) -> Dictionary:
	return {}

func contract_by_id(_id: String) -> Dictionary:
	return {}

func clamp_segment_stats(cust: Dictionary) -> Dictionary:
	return cust

func _normalize_customer_places() -> void:
	pass

func ensure_all_techs_assigned() -> void:
	pass

func _cleanup_loaded_jobs() -> void:
	pass

func _promote_queue_customers() -> void:
	pass

func apply_offline_progress(_saved_at: float) -> bool:
	return false
