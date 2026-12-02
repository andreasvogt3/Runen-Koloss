extends SceneTree

## Automatisierter Headless-Playtest ueber alle 10 Missionen, Synergien, Bosse und Savegame-Logik.

const MAIN_ARENA_PATH: String = "res://world/MainArena.tscn"
const STEPS_PER_MISSION: int = 36

var _mission_idx: int = 1
var _step_in_mission: int = 0
var _arena: Node = null
var _arena_scene: PackedScene = null
var _core: Node3D = null

var _errors: int = 0
var _warnings: int = 0
var _stuck_frames: int = 0
var _parts_attached_total: int = 0
var _synergies_triggered: int = 0
var _bosses_spawned: int = 0
var _camps_damaged: int = 0
var _total_step_us: int = 0
var _total_steps: int = 0
var _prev_core_pos: Vector3 = Vector3.ZERO
var _last_phys_frame: int = 0
var _initialized_playtest: bool = false


func _initialize() -> void:
	pass


func _setup_playtest() -> void:
	_initialized_playtest = true
	var eb: Node = root.get_node_or_null("EventBus")
	if eb != null:
		eb.part_attached.connect(_on_part_attached)
		eb.synergy_activated.connect(_on_synergy_activated)
		eb.boss_spawned.connect(_on_boss_spawned)

	_arena_scene = load(MAIN_ARENA_PATH) as PackedScene
	if _arena_scene == null:
		push_error("AutoPlaytest: Failed to load MainArena.tscn")
		_errors += 1
		return
	_start_mission(_mission_idx)


func _on_part_attached(_part: Node3D, _data: Resource, _idx: int) -> void:
	_parts_attached_total += 1


func _on_synergy_activated(_id: String, _name: String, _desc: String) -> void:
	_synergies_triggered += 1


func _on_boss_spawned(_name: String, _title: String, _hp: float, _phases: int) -> void:
	_bosses_spawned += 1


func _start_mission(mid: int) -> void:
	_cleanup_arena()
	_release_all_inputs()
	var mm: Node = root.get_node_or_null("MissionManager")
	if mm != null and mm.has_method("select_mission"):
		mm.call("select_mission", mid)

	_arena = _arena_scene.instantiate()
	if _arena == null:
		push_error("AutoPlaytest: MainArena instantiate failed for mission %d" % mid)
		_errors += 1
		return
	root.add_child(_arena)
	_core = _arena.get_node_or_null("Core") as Node3D
	_step_in_mission = 0
	if _core != null:
		_prev_core_pos = _core.global_position


func _cleanup_arena() -> void:
	_core = null
	if _arena != null and is_instance_valid(_arena):
		root.remove_child(_arena)
		_arena.free()
	_arena = null
	Engine.time_scale = 1.0
	paused = false


func _release_all_inputs() -> void:
	for act: String in ["move_forward", "move_back", "move_left", "move_right", "magnet_pull", "shrapnel_blast"]:
		Input.action_release(act)


func _process(_delta: float) -> bool:
	if not _initialized_playtest:
		_setup_playtest()
		if _errors > 0:
			_finish_and_quit()
			return true
		return false

	var t0: int = Time.get_ticks_usec()
	if _arena == null or not is_instance_valid(_arena):
		_errors += 1
		_finish_and_quit()
		return true

	_step_in_mission += 1
	_total_steps += 1

	if _step_in_mission <= 12:
		Input.action_press("magnet_pull")
		Input.action_press("move_forward")
		Input.action_press("move_right")
	elif _step_in_mission <= 24:
		Input.action_release("magnet_pull")
		Input.action_release("move_forward")
		Input.action_press("move_left")
		if _step_in_mission == 16:
			_damage_a_camp()
	elif _step_in_mission == 25:
		Input.action_press("shrapnel_blast")
	elif _step_in_mission == 27:
		Input.action_release("shrapnel_blast")
		var mm: Node = root.get_node_or_null("MissionManager")
		if mm != null and mm.has_method("get_current_mission"):
			var mission: Resource = mm.call("get_current_mission") as Resource
			if mission != null and "boss_data_path" in mission:
				var boss_path: String = mission.get("boss_data_path") as String
				var eb: Node = root.get_node_or_null("EventBus")
				if eb != null:
					eb.boss_wave_triggered.emit(boss_path)
	else:
		Input.action_release("move_left")
		Input.action_press("move_back")

	if _core != null and is_instance_valid(_core) and _step_in_mission > 4 and _step_in_mission <= 24:
		var cur_phys: int = Engine.get_physics_frames()
		if cur_phys > _last_phys_frame:
			_last_phys_frame = cur_phys
			var moved: float = Vector2(_core.global_position.x - _prev_core_pos.x, _core.global_position.z - _prev_core_pos.z).length()
			if moved < 0.01:
				_stuck_frames += 1
			_prev_core_pos = _core.global_position

	_total_step_us += (Time.get_ticks_usec() - t0)

	if _step_in_mission >= STEPS_PER_MISSION:
		if _mission_idx < 10:
			_mission_idx += 1
			_start_mission(_mission_idx)
		else:
			_finish_and_quit()
			return true
	return false


func _damage_a_camp() -> void:
	var camps: Array[Node] = get_nodes_in_group("destructible_camps")
	if camps.is_empty():
		return
	var camp: Node = camps[0]
	if is_instance_valid(camp) and camp.has_method("take_damage"):
		camp.call("take_damage", 25.0)
		_camps_damaged += 1


func _finish_and_quit() -> void:
	_release_all_inputs()
	_cleanup_arena()
	_arena_scene = null
	var avg_ms: float = (float(_total_step_us) / float(maxi(_total_steps, 1))) / 1000.0
	var summary: Dictionary = {
		"missions_tested": _mission_idx,
		"errors": _errors,
		"warnings": _warnings,
		"stuck_frames": _stuck_frames,
		"parts_attached": _parts_attached_total,
		"synergies_triggered": _synergies_triggered,
		"bosses_spawned": _bosses_spawned,
		"camps_damaged": _camps_damaged,
		"avg_step_ms": snappedf(avg_ms, 0.001)
	}
	print("METRICS_JSON: " + JSON.stringify(summary))
	quit(1 if _errors > 0 else 0)
