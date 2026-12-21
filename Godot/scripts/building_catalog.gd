class_name BuildingCatalog
extends RefCounted
## Catalogue des BuildingData plaçables, chargés depuis res://data/buildings/*.tres.
## Pour déclarer un nouveau bâtiment : créer une ressource BuildingData et l'ajouter ici
## ainsi qu'à export_files dans export_presets.cfg.

const RESOURCE_PATHS: Array[String] = [
	"res://data/buildings/deco_plant.tres",
	"res://data/buildings/waiting_bench.tres",
	"res://data/buildings/display_shelf.tres",
	"res://data/buildings/outdoor_kiosk.tres",
	"res://data/buildings/cash_register.tres",
]

static var _cache: Dictionary = {}
static var _loaded: bool = false
static var _load_errors: Array[String] = []


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_cache.clear()
	_load_errors.clear()
	for path in RESOURCE_PATHS:
		if not ResourceLoader.exists(path):
			_load_errors.append("absent: " + path)
			continue
		var res = load(path)
		if not (res is BuildingData):
			_load_errors.append("type invalide: " + path)
			continue
		var data := res as BuildingData
		if not data.is_valid_config():
			_load_errors.append("configuration invalide: " + path)
			continue
		if _cache.has(data.id):
			_load_errors.append("identifiant dupliqué: " + data.id)
			continue
		_cache[data.id] = data


static func all() -> Array[BuildingData]:
	_ensure_loaded()
	var out: Array[BuildingData] = []
	for path in RESOURCE_PATHS:
		if not ResourceLoader.exists(path):
			continue
		var res = load(path)
		if res is BuildingData:
			var data := res as BuildingData
			if _cache.get(data.id, null) == data:
				out.append(data)
	return out


static func by_id(id: String) -> BuildingData:
	_ensure_loaded()
	var res = _cache.get(id, null)
	if res is BuildingData:
		return res as BuildingData
	return null


static func has(id: String) -> bool:
	_ensure_loaded()
	return _cache.has(id)


static func load_errors() -> Array[String]:
	_ensure_loaded()
	return _load_errors.duplicate()


static func clear_cache() -> void:
	_cache.clear()
	_load_errors.clear()
	_loaded = false
