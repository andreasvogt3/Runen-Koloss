extends Node

## Verwaltet die 10-Missionen-Kampagne und speichert Fortschritt in user://savegame.json.

const SAVE_PATH: String = "user://savegame.json"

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
		var m: MissionData = load(path) as MissionData
		if m != null:
			_missions.append(m)
	_load_savegame()


func get_all_missions() -> Array[MissionData]:
	return _missions


func get_current_mission() -> MissionData:
	for m: MissionData in _missions:
		if m.mission_id == _current_mission_id:
			return m
	if not _missions.is_empty():
		return _missions[0]
	return MissionData.new()


func get_current_mission_id() -> int:
	return _current_mission_id


func select_mission(mission_id: int) -> void:
	_current_mission_id = clampi(mission_id, 1, maxi(_missions.size(), 1))


func is_mission_unlocked(mission_id: int) -> bool:
	if _unlock_all_override:
		return true
	return mission_id <= _unlocked_count


func is_mission_completed(mission_id: int) -> bool:
	return _completed_ids.has(mission_id)


func is_unlock_all_enabled() -> bool:
	return _unlock_all_override


func set_unlock_all(enabled: bool) -> void:
	_unlock_all_override = enabled
	_save_savegame()


func mark_mission_completed(mission_id: int) -> void:
	if not _completed_ids.has(mission_id):
		_completed_ids.append(mission_id)
	if mission_id >= _unlocked_count and mission_id < _missions.size():
		_unlocked_count = mission_id + 1
	_save_savegame()


func has_next_mission() -> bool:
	return _current_mission_id < _missions.size()


func advance_to_next_mission() -> void:
	if has_next_mission():
		_current_mission_id += 1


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


func _save_savegame() -> void:
	var data: Dictionary = {
		"unlocked_count": _unlocked_count,
		"completed_ids": _completed_ids,
		"unlock_all": _unlock_all_override
	}
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(data))


func _load_savegame() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.READ)
	if file == null:
		return
	var raw: Variant = JSON.parse_string(file.get_as_text())
	if not (raw is Dictionary):
		return
	var dict: Dictionary = raw as Dictionary
	_unlocked_count = maxi(dict.get("unlocked_count", 1) as int, 1)
	_unlock_all_override = dict.get("unlock_all", false) as bool
	_completed_ids.clear()
	var arr_raw: Variant = dict.get("completed_ids", [])
	if arr_raw is Array:
		for item: Variant in arr_raw as Array:
			_completed_ids.append(item as int)
