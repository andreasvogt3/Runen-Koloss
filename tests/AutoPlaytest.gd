extends SceneTree

## Automatisierter Headless-Playtest ueber alle 10 Missionen, Synergien, Bosse und Savegame-Logik.

const MAIN_ARENA_PATH: String = "res://world/MainArena.tscn"
const STEPS_PER_MISSION: int = 44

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
var _shrapnel_events: int = 0
var _bosses_spawned: int = 0
var _bosses_damaged: int = 0
var _camps_damaged: int = 0
var _savegame_ok: bool = false
var _total_step_us: int = 0
var _total_steps: int = 0
var _prev_core_pos: Vector3 = Vector3.ZERO
var _last_phys_frame: int = 0
var _initialized_playtest: bool = false
var _pending_quit_frames: int = -1
var _world_bound: float = 0.0
var _foliage_instances: int = 0
var _pois_registered: int = 0
var _momentum_events: int = 0
var _combo_events: int = 0
var _minimap_ok: bool = false
var _dist_traveled: float = 0.0
var _boost_events: int = 0
var _max_enemies_alive: int = 0
var _overload_reached: int = 0
var _max_evo_stage: int = 0
var _abilities_triggered: int = 0
var _hazards_found: int = 0
var _hazards_triggered: int = 0


func _initialize() -> void:
	pass


func _setup_playtest() -> void:
	_initialized_playtest = true
	var eb: Node = root.get_node_or_null("EventBus")
	if eb != null:
		eb.part_attached.connect(_on_part_attached)
		eb.synergy_activated.connect(_on_synergy_activated)
		eb.boss_spawned.connect(_on_boss_spawned)
		eb.shrapnel_fired.connect(_on_shrapnel_fired)
		eb.poi_registered.connect(_on_poi_registered)
		eb.momentum_updated.connect(_on_momentum_updated)
		eb.combo_updated.connect(_on_combo_updated)
		eb.speed_boost_changed.connect(_on_speed_boost_changed)
		eb.overload_changed.connect(_on_overload_changed)
		eb.core_evolution_changed.connect(_on_core_evolution_changed)
		eb.ability_triggered.connect(_on_ability_triggered)

	_test_savegame_roundtrip()

	_arena_scene = load(MAIN_ARENA_PATH) as PackedScene
	if _arena_scene == null:
		push_error("AutoPlaytest: Failed to load MainArena.tscn")
		_errors += 1
		return
	_start_mission(_mission_idx)


func _test_savegame_roundtrip() -> void:
	var mm: Node = root.get_node_or_null("MissionManager")
	if mm == null:
		_errors += 1
		return
	var had_unlock_all: bool = mm.call("is_unlock_all_enabled") as bool
	mm.call("set_unlock_all", true)
	mm.call("_load_savegame")
	var read_back: bool = mm.call("is_unlock_all_enabled") as bool
	if not read_back:
		push_error("AutoPlaytest: Savegame roundtrip failed!")
		_errors += 1
	else:
		_savegame_ok = true
	mm.call("set_unlock_all", had_unlock_all)


func _on_part_attached(_part: Node3D, _data: Resource, _idx: int) -> void:
	_parts_attached_total += 1


func _on_synergy_activated(_id: String, _name: String, _desc: String) -> void:
	_synergies_triggered += 1


func _on_boss_spawned(_name: String, _title: String, _hp: float, _phases: int) -> void:
	_bosses_spawned += 1


func _on_shrapnel_fired(_origin: Vector3, _count: int) -> void:
	_shrapnel_events += 1


func _on_poi_registered(_id: int, _ptype: int, _title: String, _pos: Vector3) -> void:
	_pois_registered += 1


func _on_momentum_updated(_ratio: float, _overdrive: bool) -> void:
	_momentum_events += 1


func _on_combo_updated(combo_count: int, _mult: float, _ratio: float) -> void:
	if combo_count > 0:
		_combo_events += 1


func _on_speed_boost_changed(_stamina: float, is_boosting: bool, _exhausted: bool) -> void:
	if is_boosting:
		_boost_events += 1


func _on_overload_changed(overload_level: int, _ratio: float, _count: int) -> void:
	if overload_level >= 1:
		_overload_reached += 1


func _on_core_evolution_changed(stage: int, _theme: String, _col: Color) -> void:
	_max_evo_stage = maxi(_max_evo_stage, stage)


func _on_ability_triggered(_slot: String, _id: String, _name: String) -> void:
	_abilities_triggered += 1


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
	var lb: Node = _arena.get_node_or_null("LevelBuilder")
	if lb != null:
		if lb.has_method("get_playable_half"):
			_world_bound = maxf(_world_bound, float(lb.call("get_playable_half")))
		if lb.has_method("get_foliage_builder"):
			var fb: Node = lb.call("get_foliage_builder") as Node
			if fb != null and fb.has_method("get_total_instance_count"):
				_foliage_instances += int(fb.call("get_total_instance_count"))
	var hud: Node = _arena.get_node_or_null("HUD")
	if hud != null and hud.has_method("get_minimap_widget"):
		if hud.call("get_minimap_widget") != null:
			_minimap_ok = true
	_hazards_found += get_nodes_in_group("world_hazards").size()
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
	for act: String in ["move_forward", "move_back", "move_left", "move_right", "magnet_pull", "shrapnel_blast", "speed_boost", "ability_q", "ability_e", "ability_r"]:
		Input.action_release(act)


func _process(_delta: float) -> bool:
	if _pending_quit_frames >= 0:
		if _pending_quit_frames > 0:
			_pending_quit_frames -= 1
			return false
		_finish_and_quit()
		return true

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
	_max_enemies_alive = maxi(_max_enemies_alive, get_nodes_in_group("enemies").size())

	if _step_in_mission <= 12:
		Input.action_press("magnet_pull")
		Input.action_press("move_forward")
		Input.action_press("move_right")
		if _step_in_mission >= 8 and _step_in_mission <= 11:
			Input.action_press("speed_boost")
		else:
			Input.action_release("speed_boost")
		if _mission_idx == 1 and _step_in_mission == 6:
			_trigger_synergy_test_parts()
	elif _step_in_mission <= 24:
		Input.action_release("speed_boost")
		Input.action_release("magnet_pull")
		Input.action_release("move_right")
		if _mission_idx == 1:
			if _step_in_mission == 14:
				Input.action_press("ability_q")
			elif _step_in_mission == 15:
				Input.action_release("ability_q")
				Input.action_press("ability_e")
			elif _step_in_mission == 16:
				Input.action_release("ability_e")
				Input.action_press("ability_r")
			elif _step_in_mission == 17:
				Input.action_release("ability_r")
		if _step_in_mission > 18:
			Input.action_release("move_forward")
		Input.action_press("move_left")
		if _step_in_mission == 16:
			_damage_a_camp()
		if _step_in_mission == 18 and _mission_idx <= 3:
			_trigger_a_hazard()
	elif _step_in_mission == 20:
		# Kurzer Tap (<0.35s): Gezielte Salve + Dash
		Input.action_press("shrapnel_blast")
	elif _step_in_mission == 22:
		Input.action_release("shrapnel_blast")
	elif _step_in_mission == 25:
		# Langes Halten (>=0.35s ueber 25+ Frames / direkt per Hold-Simulation auf Mission 1)
		Input.action_press("shrapnel_blast")
		if _mission_idx == 1 and _core != null and _core.has_method("_fire_emergency_nova"):
			_core.set("_shrapnel_cd", 0.0)
			_core.call("_fire_emergency_nova")
	elif _step_in_mission == 26 and _mission_idx == 5 and _arena != null and _core != null and _arena.has_method("_resolve_biome_strike"):
		_arena.call("_resolve_biome_strike", _core.global_position + Vector3(8.0, 0.0, 0.0), 0)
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
	elif _step_in_mission == 33:
		_damage_active_boss()
	else:
		Input.action_release("move_left")
		Input.action_press("move_back")

	if _core != null and is_instance_valid(_core) and _step_in_mission > 4 and _step_in_mission <= 24:
		var cur_phys: int = Engine.get_physics_frames()
		if cur_phys > _last_phys_frame:
			_last_phys_frame = cur_phys
			var moved: float = Vector2(_core.global_position.x - _prev_core_pos.x, _core.global_position.z - _prev_core_pos.z).length()
			_dist_traveled += moved
			if moved < 0.01:
				_stuck_frames += 1
			_prev_core_pos = _core.global_position

	_total_step_us += (Time.get_ticks_usec() - t0)

	if _step_in_mission >= STEPS_PER_MISSION:
		if _mission_idx < 10:
			_mission_idx += 1
			_start_mission(_mission_idx)
		else:
			if _synergies_triggered < 2:
				push_error("AutoPlaytest: Expected >=2 synergies triggered, got %d" % _synergies_triggered)
				_errors += 1
			if _bosses_damaged < 10:
				push_error("AutoPlaytest: Expected 10 bosses damaged, got %d" % _bosses_damaged)
				_errors += 1
			if _shrapnel_events < 2:
				push_error("AutoPlaytest: Expected >=2 shrapnel salvo/nova events, got %d" % _shrapnel_events)
				_errors += 1
			if _world_bound < 120.0:
				push_error("AutoPlaytest: Expected large world_bound >= 120.0, got %.1f" % _world_bound)
				_errors += 1
			if _foliage_instances < 10000:
				push_error("AutoPlaytest: Expected MultiMesh foliage >= 10000 across 10 missions, got %d" % _foliage_instances)
				_errors += 1
			if _pois_registered < 60:
				push_error("AutoPlaytest: Expected POIs >= 60 across 10 missions, got %d" % _pois_registered)
				_errors += 1
			if not _minimap_ok:
				push_error("AutoPlaytest: MinimapWidget not mounted on HUD!")
				_errors += 1
			if _dist_traveled < 5.0:
				push_error("AutoPlaytest: Expected dist_traveled >= 5.0, got %.1f" % _dist_traveled)
				_errors += 1
			if _combo_events < 1:
				push_error("AutoPlaytest: Expected >=1 combo event, got %d" % _combo_events)
				_errors += 1
			if _boost_events < 1:
				push_error("AutoPlaytest: Expected >=1 boost event, got %d" % _boost_events)
				_errors += 1
			if _max_enemies_alive < 12:
				push_error("AutoPlaytest: Expected max_enemies_alive >= 12, got %d" % _max_enemies_alive)
				_errors += 1
			if _overload_reached < 1:
				push_error("AutoPlaytest: Expected >=1 overload transition, got %d" % _overload_reached)
				_errors += 1
			if _max_evo_stage < 2:
				push_error("AutoPlaytest: Expected max_evo_stage >= 2, got %d" % _max_evo_stage)
				_errors += 1
			if _abilities_triggered < 2:
				push_error("AutoPlaytest: Expected >=2 Q/E/R ability triggers, got %d" % _abilities_triggered)
				_errors += 1
			if _hazards_found < 10:
				push_error("AutoPlaytest: Expected hazards_found >= 10 across 10 missions, got %d" % _hazards_found)
				_errors += 1
			if _hazards_triggered < 1:
				push_error("AutoPlaytest: Expected hazards_triggered >= 1, got %d" % _hazards_triggered)
				_errors += 1
			var final_avg_ms: float = (float(_total_step_us) / float(maxi(_total_steps, 1))) / 1000.0
			if final_avg_ms >= 2.0:
				push_error("AutoPlaytest: Expected avg_step_ms < 2.0, got %.3f" % final_avg_ms)
				_errors += 1
			_release_all_inputs()
			_cleanup_arena()
			_arena_scene = null
			var sound_mgr: Node = root.get_node_or_null("SoundManager")
			if is_instance_valid(sound_mgr) and sound_mgr.has_method("stop_all_for_shutdown"):
				sound_mgr.call("stop_all_for_shutdown")
			_pending_quit_frames = 4
			return false
	return false


func _trigger_synergy_test_parts() -> void:
	if _core == null:
		return
	var sock_mgr: Node = _core.get_node_or_null("SocketManager")
	var part_scene: PackedScene = load("res://parts/BasePart.tscn") as PackedScene
	if sock_mgr == null or part_scene == null:
		return

	var test_paths: Array[String] = [
		"res://parts/resources/spear_barricade.tres",
		"res://parts/resources/spear_barricade.tres",
		"res://parts/resources/ballista.tres",
		"res://parts/resources/ballista.tres",
		"res://parts/resources/ballista.tres",
		"res://parts/resources/wood_palisade.tres",
		"res://parts/resources/powder_barrel.tres",
		"res://parts/resources/powder_barrel.tres",
		"res://parts/resources/windmill_blade.tres",
		"res://parts/resources/windmill_blade.tres",
		"res://parts/resources/rune_crystal.tres",
		"res://parts/resources/rune_crystal.tres",
		"res://parts/resources/castle_merlon.tres",
		"res://parts/resources/castle_merlon.tres",
		"res://parts/resources/castle_merlon.tres",
		"res://parts/resources/wood_shield.tres",
		"res://parts/resources/wood_shield.tres",
		"res://parts/resources/iron_ram.tres",
		"res://parts/resources/iron_ram.tres"
	]
	for p: String in test_paths:
		var pd: Resource = load(p) as Resource
		var part: Node3D = part_scene.instantiate() as Node3D
		if pd == null or part == null:
			continue
		part.call("setup", pd, 0, Vector3.ZERO)
		_arena.add_child(part)
		part.global_position = _core.global_position
		var idx: int = sock_mgr.call("request_socket_for_part", part) as int
		if idx != -1:
			sock_mgr.call("attach_part_to_socket", part, idx)
			if p.ends_with("wood_palisade.tres") and part.has_method("ignite"):
				part.call("ignite", 6.0)


func _damage_active_boss() -> void:
	var bosses: Array[Node] = get_nodes_in_group("bosses")
	if bosses.is_empty():
		return
	var boss: Node = bosses[0]
	if is_instance_valid(boss) and boss.has_method("take_damage"):
		var hp_before: float = boss.get("current_hp") as float
		boss.call("take_damage", 320.0, Vector3.ZERO, false)
		var hp_after: float = boss.get("current_hp") as float
		if hp_after < hp_before:
			_bosses_damaged += 1


func _damage_a_camp() -> void:
	var camps: Array[Node] = get_nodes_in_group("destructible_camps")
	if camps.is_empty():
		return
	var camp: Node = camps[0]
	if is_instance_valid(camp) and camp.has_method("take_damage"):
		camp.call("take_damage", 120.0)
		_camps_damaged += 1


func _trigger_a_hazard() -> void:
	var hazards: Array[Node] = get_nodes_in_group("world_hazards")
	if hazards.is_empty():
		return
	var pick_idx: int = (_mission_idx - 1) % hazards.size()
	var hz: Node = hazards[pick_idx]
	if is_instance_valid(hz) and hz.has_method("take_damage"):
		hz.call("take_damage", 120.0, Vector3.FORWARD, true)
		_hazards_triggered += 1


func _finish_and_quit() -> void:
	_release_all_inputs()
	_cleanup_arena()
	_arena_scene = null
	var sound_mgr: Node = root.get_node_or_null("SoundManager")
	if is_instance_valid(sound_mgr) and sound_mgr.has_method("stop_all_for_shutdown"):
		sound_mgr.call("stop_all_for_shutdown")
	var avg_ms: float = (float(_total_step_us) / float(maxi(_total_steps, 1))) / 1000.0
	var summary: Dictionary = {
		"missions_tested": _mission_idx,
		"errors": _errors,
		"warnings": _warnings,
		"stuck_frames": _stuck_frames,
		"parts_attached": _parts_attached_total,
		"synergies_triggered": _synergies_triggered,
		"shrapnel_events": _shrapnel_events,
		"bosses_spawned": _bosses_spawned,
		"bosses_damaged": _bosses_damaged,
		"camps_damaged": _camps_damaged,
		"savegame_ok": _savegame_ok,
		"world_bound": snappedf(_world_bound, 0.1),
		"foliage_instances": _foliage_instances,
		"pois_registered": _pois_registered,
		"minimap_ok": _minimap_ok,
		"momentum_events": _momentum_events,
		"combo_events": _combo_events,
		"boost_events": _boost_events,
		"max_enemies_alive": _max_enemies_alive,
		"overload_reached": _overload_reached,
		"max_evo_stage": _max_evo_stage,
		"abilities_triggered": _abilities_triggered,
		"hazards_found": _hazards_found,
		"hazards_triggered": _hazards_triggered,
		"dist_traveled": snappedf(_dist_traveled, 0.1),
		"avg_step_ms": snappedf(avg_ms, 0.001)
	}
	print("METRICS_JSON: " + JSON.stringify(summary))
	quit(1 if _errors > 0 else 0)
