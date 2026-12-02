extends Node

## Verwaltet die 10-Missionen-Kampagne und speichert Fortschritt in user://savegame.json.

const SAVE_PATH: String = "user://savegame.json"
const SAVE_TMP_PATH: String = "user://savegame.json.tmp"
const SAVE_SCHEMA_VERSION: int = 1

const MISSION_PATHS: Array[String] = [
	"res://world/missions/mission_01.tres",
	"res://world/missions/mission_02.tres",
	"res://world/missions/mission_03.tres",
	"res://world/missions/mission_04.tres",
	"res://world/missions/mission_05.tres",
	"res://world/missions/mission_06.tres",
	"res://world/missions/mission_07.tres",
	"res://world/missions/mission_08.tres",
	"res://world/missions/mission_09.tres",
	"res://world/missions/mission_10.tres"
]

var _missions: Array[MissionData] = []
var _current_mission_id: int = 1
var _unlocked_count: int = 1
var _completed_ids: Array[int] = []
var _unlock_all_override: bool = false


func _ready() -> void:
	for path: String in MISSION_PATHS:
		if path.is_empty() or not ResourceLoader.exists(path):
			continue
		var loaded: Resource = load(path)
		if is_instance_valid(loaded) and loaded is MissionData:
			var mission: MissionData = loaded as MissionData
			if mission.mission_id >= 1:
				_missions.append(mission)
	_current_mission_id = clampi(_current_mission_id, 1, _get_max_mission_id())
	_load_savegame()


func get_all_missions() -> Array[MissionData]:
	return _missions


func get_current_mission() -> MissionData:
	for m: MissionData in _missions:
		if is_instance_valid(m) and m.mission_id == _current_mission_id:
			return m
	for m: MissionData in _missions:
		if is_instance_valid(m):
			return m
	return MissionData.new()


func get_current_mission_id() -> int:
	return _current_mission_id


func select_mission(mission_id: int) -> void:
	if _missions.is_empty():
		_current_mission_id = 1
		return
	_current_mission_id = clampi(mission_id, 1, _get_max_mission_id())


func is_mission_unlocked(mission_id: int) -> bool:
	if not _is_valid_mission_id(mission_id):
		return false
	if _unlock_all_override:
		return true
	return mission_id <= _unlocked_count


func is_mission_completed(mission_id: int) -> bool:
	if not _is_valid_mission_id(mission_id):
		return false
	return _completed_ids.has(mission_id)


func is_unlock_all_enabled() -> bool:
	return _unlock_all_override


func set_unlock_all(enabled: bool) -> void:
	_unlock_all_override = bool(enabled)
	save_progress()


func mark_mission_completed(mission_id: int) -> void:
	if _missions.is_empty() or not _is_valid_mission_id(mission_id):
		return
	if not _completed_ids.has(mission_id):
		_completed_ids.append(mission_id)
		_completed_ids.sort()
	var max_id: int = _get_max_mission_id()
	if mission_id >= _unlocked_count and mission_id < max_id:
		_unlocked_count = clampi(mission_id + 1, 1, max_id)
	save_progress()


func has_next_mission() -> bool:
	if _missions.is_empty():
		return false
	return _current_mission_id >= 1 and _current_mission_id < _get_max_mission_id()


func advance_to_next_mission() -> void:
	if _missions.is_empty():
		_current_mission_id = 1
		return
	var max_id: int = _get_max_mission_id()
	if _current_mission_id < 1:
		_current_mission_id = 1
		return
	if _current_mission_id < max_id:
		_current_mission_id = clampi(_current_mission_id + 1, 1, max_id)


func get_biome_label(biome: int) -> String:
	match biome:
		MissionData.BiomeType.MILL_VILLAGE:
			return "Bauerndorf"
		MissionData.BiomeType.MARKET_TOWN:
			return "Marktplatz"
		MissionData.BiomeType.RIVER_BRIDGE:
			return "Flussbruecke"
		MissionData.BiomeType.MISTY_FOREST:
			return "Nebelwald"
		MissionData.BiomeType.STONE_QUARRY:
			return "Steinbruch"
		MissionData.BiomeType.RUINED_ABBEY:
			return "Klosterruine"
		MissionData.BiomeType.WAR_CAMP:
			return "Heerlager"
		MissionData.BiomeType.BURNING_FIELDS:
			return "Kornfelder"
		MissionData.BiomeType.CASTLE_BASTION:
			return "Vorburg"
		MissionData.BiomeType.THRONE_COURT:
			return "Thronhof"
	return "Schlachtfeld"


func save_progress() -> bool:
	var max_id: int = _get_max_mission_id()
	_unlocked_count = clampi(_unlocked_count, 1, max_id)
	_completed_ids = _sanitize_completed_ids(_completed_ids, max_id)
	var data: Dictionary = {
		"schema_version": SAVE_SCHEMA_VERSION,
		"unlocked_count": _unlocked_count,
		"completed_ids": _completed_ids,
		"unlock_all": _unlock_all_override
	}
	var payload: String = JSON.stringify(data)
	if payload.is_empty():
		return false

	var tmp_file: FileAccess = FileAccess.open(SAVE_TMP_PATH, FileAccess.WRITE)
	if tmp_file == null:
		return _write_direct_fallback(SAVE_PATH, payload)
	var wrote: bool = tmp_file.store_string(payload)
	var write_err: Error = tmp_file.get_error()
	tmp_file.flush()
	tmp_file.close()
	if not wrote or (write_err != OK and write_err != ERR_FILE_EOF):
		_remove_file_if_exists(SAVE_TMP_PATH)
		return false

	var tmp_abs: String = ProjectSettings.globalize_path(SAVE_TMP_PATH)
	var dst_abs: String = ProjectSettings.globalize_path(SAVE_PATH)
	var rename_err: Error = DirAccess.rename_absolute(tmp_abs, dst_abs)
	if rename_err == OK:
		return true

	_remove_file_if_exists(SAVE_PATH)
	rename_err = DirAccess.rename_absolute(tmp_abs, dst_abs)
	if rename_err == OK:
		return true

	_remove_file_if_exists(SAVE_TMP_PATH)
	return _write_direct_fallback(SAVE_PATH, payload)


func load_progress() -> bool:
	if not FileAccess.file_exists(SAVE_PATH):
		_reset_progress_defaults()
		return false
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		_reset_progress_defaults()
		return false
	var raw_text: String = file.get_as_text()
	var read_err: Error = file.get_error()
	file.close()
	if read_err != OK and read_err != ERR_FILE_EOF:
		_reset_progress_defaults()
		return false
	if raw_text.strip_edges().is_empty():
		_reset_progress_defaults()
		return false

	var json: JSON = JSON.new()
	var parse_err: Error = json.parse(raw_text)
	if parse_err != OK:
		_reset_progress_defaults()
		return false
	var parsed: Variant = json.data
	if typeof(parsed) != TYPE_DICTIONARY:
		_reset_progress_defaults()
		return false

	var dict: Dictionary = parsed as Dictionary
	if dict.has("schema_version"):
		var ver_raw: Variant = dict.get("schema_version")
		if not _is_valid_json_int(ver_raw):
			_reset_progress_defaults()
			return false
		var ver: int = _extract_json_int(ver_raw, 0)
		if ver < 1 or ver > SAVE_SCHEMA_VERSION:
			_reset_progress_defaults()
			return false

	var max_id: int = _get_max_mission_id()
	var unlocked_raw: Variant = dict.get("unlocked_count", 1)
	var parsed_unlocked: int = _extract_json_int(unlocked_raw, 1)
	var validated_unlocked: int = clampi(parsed_unlocked, 1, max_id)

	var unlock_all_raw: Variant = dict.get("unlock_all", false)
	var validated_unlock_all: bool = false
	if typeof(unlock_all_raw) == TYPE_BOOL:
		validated_unlock_all = unlock_all_raw as bool

	var validated_completed: Array[int] = []
	var completed_raw: Variant = dict.get("completed_ids", [])
	if typeof(completed_raw) == TYPE_ARRAY:
		var raw_arr: Array = completed_raw as Array
		for item: Variant in raw_arr:
			if not _is_valid_json_int(item):
				continue
			var cid: int = _extract_json_int(item, 0)
			if cid >= 1 and cid <= max_id and not validated_completed.has(cid):
				validated_completed.append(cid)
		validated_completed.sort()

	if not validated_completed.is_empty():
		var highest_completed: int = validated_completed[validated_completed.size() - 1]
		validated_unlocked = maxi(validated_unlocked, clampi(highest_completed + 1, 1, max_id))

	_unlocked_count = validated_unlocked
	_unlock_all_override = validated_unlock_all
	_completed_ids = validated_completed
	_current_mission_id = clampi(_current_mission_id, 1, max_id)
	return true


func _save_savegame() -> void:
	save_progress()


func _load_savegame() -> void:
	load_progress()


func _reset_progress_defaults() -> void:
	_unlocked_count = 1
	_completed_ids.clear()
	_unlock_all_override = false
	_current_mission_id = clampi(_current_mission_id, 1, _get_max_mission_id())


func _get_max_mission_id() -> int:
	return maxi(_missions.size(), 1)


func _is_valid_mission_id(mission_id: int) -> bool:
	if _missions.is_empty():
		return false
	return mission_id >= 1 and mission_id <= _get_max_mission_id()


func _sanitize_completed_ids(ids: Array[int], max_id: int) -> Array[int]:
	var clean: Array[int] = []
	for cid: int in ids:
		if cid >= 1 and cid <= max_id and not clean.has(cid):
			clean.append(cid)
	clean.sort()
	return clean


func _is_valid_json_int(val: Variant) -> bool:
	var t: int = typeof(val)
	if t == TYPE_INT:
		return true
	if t == TYPE_FLOAT:
		var f: float = val as float
		if is_nan(f) or is_inf(f):
			return false
		if f < -2147483648.0 or f > 2147483647.0:
			return false
		return is_equal_approx(f, floor(f))
	return false


func _extract_json_int(val: Variant, fallback: int) -> int:
	if not _is_valid_json_int(val):
		return fallback
	if typeof(val) == TYPE_INT:
		return val as int
	return int(round(val as float))


func _write_direct_fallback(path: String, payload: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	var wrote: bool = file.store_string(payload)
	var write_err: Error = file.get_error()
	file.flush()
	file.close()
	return wrote and (write_err == OK or write_err == ERR_FILE_EOF)


func _remove_file_if_exists(path: String) -> void:
	if FileAccess.file_exists(path):
		var abs_path: String = ProjectSettings.globalize_path(path)
		DirAccess.remove_absolute(abs_path)
