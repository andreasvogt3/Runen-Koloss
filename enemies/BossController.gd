class_name BossController
extends CharacterBody3D

## Steuert alle 10 mechanisch einzigartigen Bosskaempfe mit klaren Boden-Telegraphen und Phasen.

enum TelegraphAction {
	NONE,
	CHARGE,
	LEAP,
	PYRO_VOLLEY,
	SHIELD_SLAM,
	SAW_WHIRL,
	GRANITE_SLAM
}

const ARENA_BOUND: float = 27.5
const FOOTMAN_DATA_PATH: String = "res://enemies/data/footman.tres"
const ARCHER_DATA_PATH: String = "res://enemies/data/archer.tres"
const BALLISTA_PART_PATH: String = "res://parts/resources/ballista.tres"
const BASE_ENEMY_SCENE_PATH: String = "res://enemies/BaseEnemy.tscn"

const TELEGRAPH_BASE_ALPHA: float = 0.18
const TELEGRAPH_RIM_ALPHA: float = 0.85
const TELEGRAPH_FILL_ALPHA: float = 0.38
const TELEGRAPH_GROUND_OFFSET: float = 0.14

const STUN_STARS_HEIGHT: float = 3.65
const STUN_STARS_RADIUS: float = 0.95
const STUN_STARS_SPIN_SPEED: float = 5.5

const SHIELD_BLOCK_DOT_THRESHOLD: float = 0.20
const SHIELD_BLOCK_DAMAGE_MULT: float = 0.15
const SHIELD_BREAK_DAMAGE_MULT: float = 1.30
const SHIELD_HEAVY_BREAK_THRESHOLD: float = 85.0
const SHIELD_SHRAPNEL_STUN_DURATION: float = 3.2
const SHRAPNEL_INTERRUPT_STUN_DURATION: float = 1.25
const SHIELD_CLANK_COOLDOWN: float = 0.18

const WAGON_CHARGE_DIST: float = 11.5
const WAGON_CHARGE_DUR: float = 0.72
const WAGON_WINDUP_DUR: float = 0.85
const WAGON_CAMP_CRASH_STUN: float = 1.85
const WAGON_WALL_CRASH_STUN: float = 1.25
const WAGON_RECOVERY_DUR: float = 0.80

const PYRO_WINDUP_DUR: float = 0.65
const PYRO_RECOVERY_DUR: float = 0.85
const PYRO_TRAIL_INTERVAL: float = 0.95
const PYRO_TRAIL_RADIUS: float = 2.0
const PYRO_TRAIL_DURATION: float = 3.5
const PYRO_TRAIL_DPS: float = 9.0
const PYRO_ARROW_SPEED: float = 17.5

const SHIELD_CHARGE_DIST: float = 9.0
const SHIELD_CHARGE_DUR: float = 0.65
const SHIELD_CHARGE_WINDUP: float = 0.85
const SHIELD_SLAM_RADIUS: float = 4.6
const SHIELD_SLAM_WINDUP: float = 0.80
const SHIELD_RECOVERY_DUR: float = 1.00

const SAW_CHARGE_DIST: float = 11.5
const SAW_CHARGE_DUR: float = 0.72
const SAW_CHARGE_WINDUP: float = 0.80
const SAW_WHIRL_RADIUS: float = 5.0
const SAW_WHIRL_WINDUP: float = 0.85
const SAW_STONE_JAM_STUN: float = 2.0
const SAW_STONE_SELF_DAMAGE: float = 55.0
const SAW_RECOVERY_DUR: float = 0.85

const GRANITE_LEAP_WINDUP: float = 0.75
const GRANITE_LEAP_FLIGHT: float = 0.65
const GRANITE_LEAP_ARC_HEIGHT: float = 7.5
const GRANITE_LEAP_RADIUS: float = 5.2
const GRANITE_SLAM_RADIUS: float = 6.2
const GRANITE_SLAM_WINDUP: float = 0.90
const GRANITE_RECOVERY_DUR: float = 0.95

@export var boss_data: BossData = null

@onready var visual_root: Node3D = $VisualRoot
@onready var collision_shape: CollisionShape3D = $CollisionShape3D

var current_hp: float = 600.0
var max_hp: float = 600.0
var current_phase: int = 1
var is_twin_partner: bool = false

var _twin_partner_ref: BossController = null
var _tether_mesh: MeshInstance3D = null
var _is_enraged: bool = false

var _spin_pivot: Node3D = null
var _beams_pivot: Node3D = null
var _orbit_pivot: Node3D = null
var _pod_nodes: Array[Node3D] = []
var _pod_hps: Array[float] = [150.0, 150.0]
var _stun_stars_pivot: Node3D = null
var _active_telegraphs: Array[Node3D] = []

var _special_timer: float = 2.6
var _contact_cd: float = 0.0
var _stagger_timer: float = 0.0
var _recovery_timer: float = 0.0
var _impale_timer: float = 0.0
var _burn_timer: float = 0.0
var _burn_tick: float = 0.0
var _oil_trail_timer: float = 0.0
var _beam_tick_timer: float = 0.0
var _shield_clank_cd: float = 0.0
var _special_cycle: int = 0

var _is_charging: bool = false
var _is_telegraphing: bool = false
var _telegraph_action: TelegraphAction = TelegraphAction.NONE
var _telegraph_timer: float = 0.0
var _telegraph_duration: float = 0.0
var _charge_dir: Vector3 = Vector3.FORWARD
var _charge_timer: float = 0.0
var _charge_dur_total: float = 0.72
var _charge_speed: float = 14.0
var _slam_target: Vector3 = Vector3.ZERO
var _slam_radius: float = 4.5
var _is_leaping: bool = false
var _leap_elapsed: float = 0.0
var _leap_start: Vector3 = Vector3.ZERO
var _leap_target: Vector3 = Vector3.ZERO
var _is_dead: bool = false
var _knockback_vel: Vector3 = Vector3.ZERO


func configure(data: BossData, twin_partner_mode: bool = false) -> void:
	boss_data = data
	is_twin_partner = twin_partner_mode
	if boss_data != null:
		max_hp = boss_data.max_hp
		current_hp = max_hp


func set_twin_partner(partner: BossController) -> void:
	_twin_partner_ref = partner


func _ready() -> void:
	add_to_group("enemies")
	add_to_group("bosses")

	if boss_data == null:
		return

	max_hp = boss_data.max_hp
	current_hp = max_hp

	var cyl: CylinderShape3D = CylinderShape3D.new()
	cyl.radius = boss_data.collision_radius
	cyl.height = 2.8
	collision_shape.shape = cyl

	var parts_dict: Dictionary = VisualBuilder.build_boss_visual(visual_root, boss_data)
	var raw_spin: Variant = parts_dict.get("spin", null)
	if is_instance_valid(raw_spin):
		_spin_pivot = raw_spin as Node3D
	var raw_beams: Variant = parts_dict.get("beams", null)
	if is_instance_valid(raw_beams):
		_beams_pivot = raw_beams as Node3D
	var raw_orbit: Variant = parts_dict.get("orbit", null)
	if is_instance_valid(raw_orbit):
		_orbit_pivot = raw_orbit as Node3D
	var raw_pods: Variant = parts_dict.get("pods", [])
	if raw_pods is Array:
		for p: Variant in raw_pods as Array:
			if is_instance_valid(p):
				var pod: Node3D = p as Node3D
				if pod != null:
					_pod_nodes.append(pod)

	_build_stun_stars()

	if boss_data.archetype == BossData.BossArchetype.TWIN_TOWERS and not is_twin_partner:
		_build_twin_tether()

	_special_timer = maxf(boss_data.special_cooldown * 0.6, 1.5)
	if not is_twin_partner:
		var title_suffix: String = boss_data.boss_title
		EventBus.boss_spawned.emit(boss_data.boss_name, title_suffix, max_hp, boss_data.phase_count)
		EventBus.boss_hp_changed.emit(current_hp, max_hp, current_phase, boss_data.phase_count)


func _build_stun_stars() -> void:
	_stun_stars_pivot = Node3D.new()
	_stun_stars_pivot.name = "StunStarsPivot"
	_stun_stars_pivot.position = Vector3(0.0, STUN_STARS_HEIGHT, 0.0)
	_stun_stars_pivot.visible = false
	add_child(_stun_stars_pivot)

	var star_mat: StandardMaterial3D = VisualBuilder.make_material(VisualBuilder.COL_GOLD, 1.9, 0.1, 0.25)
	for i: int in range(3):
		var star: MeshInstance3D = MeshInstance3D.new()
		var box: BoxMesh = BoxMesh.new()
		box.size = Vector3(0.24, 0.24, 0.24)
		star.mesh = box
		star.material_override = star_mat
		star.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var ang: float = (float(i) / 3.0) * TAU
		star.position = Vector3(cos(ang) * STUN_STARS_RADIUS, 0.0, sin(ang) * STUN_STARS_RADIUS)
		star.rotation_degrees = Vector3(45.0, rad_to_deg(ang), 45.0)
		_stun_stars_pivot.add_child(star)


func _build_twin_tether() -> void:
	_tether_mesh = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(0.22, 0.22, 1.0)
	_tether_mesh.mesh = box
	_tether_mesh.material_override = MedievalMaterials.get_material(MedievalMaterials.MatType.BURNISHED_GOLD)
	_tether_mesh.top_level = true
	_tether_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_tether_mesh)


func _physics_process(delta: float) -> void:
	if _is_dead or boss_data == null:
		return

	_contact_cd = maxf(_contact_cd - delta, 0.0)
	_stagger_timer = maxf(_stagger_timer - delta, 0.0)
	_recovery_timer = maxf(_recovery_timer - delta, 0.0)
	_impale_timer = maxf(_impale_timer - delta, 0.0)
	_shield_clank_cd = maxf(_shield_clank_cd - delta, 0.0)
	_process_burn(delta)

	if _stun_stars_pivot != null and is_instance_valid(_stun_stars_pivot):
		_stun_stars_pivot.visible = _stagger_timer > 0.0
		if _stagger_timer > 0.0:
			_stun_stars_pivot.rotate_y(delta * STUN_STARS_SPIN_SPEED)

	if _spin_pivot != null and is_instance_valid(_spin_pivot):
		var saw_spin: float = 0.0 if _stagger_timer > 0.0 else (24.0 if (_is_telegraphing or _is_charging) else 9.5)
		_spin_pivot.rotate_y(delta * saw_spin)
	if _beams_pivot != null and is_instance_valid(_beams_pivot):
		_beams_pivot.rotate_y(delta * (1.35 if current_phase >= 2 else 0.95))
		_check_beam_hits(delta)
	if _orbit_pivot != null and is_instance_valid(_orbit_pivot):
		_orbit_pivot.rotate_y(delta * 1.8)

	_update_twin_state()

	var core: Node3D = _find_core()
	if core == null:
		return

	if _is_telegraphing and _telegraph_action != TelegraphAction.NONE:
		_telegraph_timer -= delta
		_update_telegraph_pose(delta)
		if _telegraph_timer <= 0.0:
			_execute_telegraph_action()

	if _is_leaping:
		_process_leap(delta)
		return

	if _is_charging:
		_process_charge(delta, core)
		return

	var to_core: Vector3 = Vector3(core.global_position.x - global_position.x, 0.0, core.global_position.z - global_position.z)
	var dist_to_core: float = to_core.length()
	var dir_to_core: Vector3 = to_core.normalized() if dist_to_core > 0.01 else Vector3.FORWARD

	if _stagger_timer <= 0.0 and _recovery_timer <= 0.0 and not _is_telegraphing:
		_special_timer -= delta
		if _special_timer <= 0.0:
			var cd_scale: float = 0.72 if (_is_enraged or current_phase >= 2) else 1.0
			_special_timer = boss_data.special_cooldown * cd_scale
			_trigger_archetype_special(core, dir_to_core)

	var move_dir: Vector3 = Vector3.ZERO
	if _stagger_timer <= 0.0 and _recovery_timer <= 0.0 and not _is_telegraphing:
		if boss_data.archetype == BossData.BossArchetype.FIRE_TREBUCHET:
			if dist_to_core > 18.0:
				move_dir = dir_to_core
		elif dist_to_core > boss_data.collision_radius + 0.9:
			move_dir = dir_to_core

	var speed_mult: float = 1.55 if _is_enraged else (1.2 if current_phase >= 2 else 1.0)
	if _impale_timer > 0.0:
		speed_mult *= 0.45
	_knockback_vel = _knockback_vel.lerp(Vector3.ZERO, minf(delta * 10.0, 1.0))
	velocity = Vector3(move_dir.x * boss_data.move_speed * speed_mult + _knockback_vel.x, 0.0, move_dir.z * boss_data.move_speed * speed_mult + _knockback_vel.z)
	move_and_slide()

	global_position.x = clampf(global_position.x, -ARENA_BOUND, ARENA_BOUND)
	global_position.z = clampf(global_position.z, -ARENA_BOUND, ARENA_BOUND)
	global_position.y = MedievalLevelBuilder.get_ground_y(get_tree(), global_position.x, global_position.z)

	if dir_to_core.length_squared() > 0.01 and not _is_telegraphing and _stagger_timer <= 0.0:
		var turn_rate: float = 2.4 if boss_data.archetype == BossData.BossArchetype.SHIELD_COLOSSUS else 5.5
		if _recovery_timer > 0.0:
			turn_rate *= 0.25
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(dir_to_core.x, dir_to_core.z), minf(delta * turn_rate, 1.0))

	_update_visual_pose_restoration(delta)

	if boss_data.archetype == BossData.BossArchetype.PYRO_CART and _stagger_timer <= 0.0 and not _is_telegraphing:
		_oil_trail_timer += delta
		if _oil_trail_timer >= PYRO_TRAIL_INTERVAL:
			_oil_trail_timer = 0.0
			EventBus.spawn_fire_zone.emit(global_position, PYRO_TRAIL_RADIUS, PYRO_TRAIL_DURATION, PYRO_TRAIL_DPS)

	if _contact_cd <= 0.0 and _stagger_timer <= 0.0 and dist_to_core <= boss_data.collision_radius + 1.35:
		_contact_cd = 1.0
		_hit_player_or_parts(core, dir_to_core, boss_data.contact_damage)


func _update_telegraph_pose(delta: float) -> void:
	if visual_root == null or not is_instance_valid(visual_root):
		return
	var progress: float = 1.0 - clampf(_telegraph_timer / maxf(_telegraph_duration, 0.01), 0.0, 1.0)
	match _telegraph_action:
		TelegraphAction.CHARGE:
			visual_root.rotation.x = lerpf(visual_root.rotation.x, -0.12, minf(delta * 10.0, 1.0))
			visual_root.rotation.z = sin(progress * 42.0) * 0.04
		TelegraphAction.LEAP:
			visual_root.position.y = lerpf(visual_root.position.y, -0.35, minf(delta * 10.0, 1.0))
			visual_root.rotation.z = sin(progress * 36.0) * 0.04
		TelegraphAction.PYRO_VOLLEY, TelegraphAction.SHIELD_SLAM, TelegraphAction.SAW_WHIRL, TelegraphAction.GRANITE_SLAM:
			visual_root.position.y = lerpf(visual_root.position.y, -0.18, minf(delta * 10.0, 1.0))
			visual_root.rotation.z = sin(progress * 40.0) * 0.05


func _update_visual_pose_restoration(delta: float) -> void:
	if visual_root == null or not is_instance_valid(visual_root) or _is_telegraphing:
		return
	if _stagger_timer > 0.0:
		visual_root.rotation.z = sin(_stagger_timer * 18.0) * 0.07
		visual_root.rotation.x = lerpf(visual_root.rotation.x, 0.10, minf(delta * 8.0, 1.0))
		visual_root.position.y = lerpf(visual_root.position.y, -0.14, minf(delta * 8.0, 1.0))
		return
	if _recovery_timer > 0.0:
		var rec_dip: float = -0.20 if boss_data.archetype == BossData.BossArchetype.GRANITE_BREAKER else -0.08
		visual_root.position.y = lerpf(visual_root.position.y, rec_dip, minf(delta * 10.0, 1.0))
		visual_root.rotation.x = lerpf(visual_root.rotation.x, 0.08, minf(delta * 10.0, 1.0))
		visual_root.rotation.z = lerpf(visual_root.rotation.z, 0.0, minf(delta * 12.0, 1.0))
		return
	visual_root.position.y = lerpf(visual_root.position.y, 0.0, minf(delta * 12.0, 1.0))
	visual_root.rotation.x = lerpf(visual_root.rotation.x, 0.0, minf(delta * 12.0, 1.0))
	visual_root.rotation.z = lerpf(visual_root.rotation.z, 0.0, minf(delta * 12.0, 1.0))


func _execute_telegraph_action() -> void:
	var action: TelegraphAction = _telegraph_action
	_telegraph_action = TelegraphAction.NONE
	_is_telegraphing = false
	_telegraph_timer = 0.0

	match action:
		TelegraphAction.CHARGE:
			_is_charging = true
			_charge_timer = _charge_dur_total
			if boss_data.archetype == BossData.BossArchetype.HARVEST_WAGON:
				SoundManager.play_sfx("wood_splinter", -2.5)
			elif boss_data.archetype == BossData.BossArchetype.SHIELD_COLOSSUS:
				SoundManager.play_sfx("iron_clank", -2.0)
			else:
				SoundManager.play_sfx("stone_crash", -3.0)
			VisualBuilder.spawn_burst_particles(get_tree().current_scene, global_position + Vector3(0.0, 0.4, 0.0), boss_data.accent_color, 10, 6.0, 0.18)
		TelegraphAction.LEAP:
			_is_leaping = true
			_leap_elapsed = 0.0
			SoundManager.play_sfx("stone_crash", -2.5)
		TelegraphAction.PYRO_VOLLEY:
			_execute_pyro_volley()
		TelegraphAction.SHIELD_SLAM:
			_execute_shield_slam()
		TelegraphAction.SAW_WHIRL:
			_execute_saw_whirl()
		TelegraphAction.GRANITE_SLAM:
			_execute_granite_slam()


func _update_twin_state() -> void:
	if boss_data.archetype != BossData.BossArchetype.TWIN_TOWERS:
		return
	var partner_alive: bool = _twin_partner_ref != null and is_instance_valid(_twin_partner_ref) and not _twin_partner_ref._is_dead
	if not partner_alive and not _is_enraged:
		_is_enraged = true
		current_phase = 2
		VisualBuilder.flash_node_meshes(visual_root, 0.16)
		EventBus.boss_hp_changed.emit(current_hp, max_hp, current_phase, boss_data.phase_count)
	if _tether_mesh != null and is_instance_valid(_tether_mesh):
		if partner_alive:
			var p1: Vector3 = global_position + Vector3(0.0, 2.8, 0.0)
			var p2: Vector3 = _twin_partner_ref.global_position + Vector3(0.0, 2.8, 0.0)
			_tether_mesh.visible = true
			_tether_mesh.global_position = (p1 + p2) * 0.5
			if p1.distance_to(p2) > 0.2:
				_tether_mesh.look_at(p2, Vector3.UP)
				_tether_mesh.scale = Vector3(1.0, 1.0, p1.distance_to(p2))
		else:
			_tether_mesh.visible = false


func _trigger_archetype_special(core: Node3D, dir_to_core: Vector3) -> void:
	match boss_data.archetype:
		BossData.BossArchetype.HARVEST_WAGON:
			_start_boss_charge(dir_to_core, WAGON_CHARGE_DIST, WAGON_CHARGE_DUR, WAGON_WINDUP_DUR, VisualBuilder.COL_CRIMSON)
		BossData.BossArchetype.PYRO_CART:
			_start_pyro_volley(core.global_position)
		BossData.BossArchetype.SHIELD_COLOSSUS:
			if current_phase >= 2 and (_special_cycle % 2 == 1):
				_start_shield_slam()
			else:
				_start_boss_charge(dir_to_core, SHIELD_CHARGE_DIST, SHIELD_CHARGE_DUR, SHIELD_CHARGE_WINDUP, VisualBuilder.COL_GOLD)
			_special_cycle += 1
		BossData.BossArchetype.FOREST_SAW:
			if current_phase >= 2 and (_special_cycle % 2 == 1):
				_start_saw_whirl()
			else:
				_start_boss_charge(dir_to_core, SAW_CHARGE_DIST, SAW_CHARGE_DUR, SAW_CHARGE_WINDUP, VisualBuilder.COL_CRIMSON)
			_special_cycle += 1
		BossData.BossArchetype.GRANITE_BREAKER:
			if current_phase >= 2 and (_special_cycle % 2 == 1):
				_start_granite_slam()
			else:
				_start_telegraphed_leap(core.global_position)
			_special_cycle += 1
		BossData.BossArchetype.BELL_SHRINE:
			_ring_bell_summon()
		BossData.BossArchetype.IRON_TRAIN:
			_fire_pod_bolts(core.global_position)
		BossData.BossArchetype.FIRE_TREBUCHET:
			_lob_fire_barrels(core.global_position, 5, 4.6)
		BossData.BossArchetype.TWIN_TOWERS:
			_lob_fire_barrels(core.global_position, 3 if _is_enraged else 2, 3.6)
		BossData.BossArchetype.RUNE_TITAN:
			_run_titan_special(core, dir_to_core)


func _start_boss_charge(dir: Vector3, distance: float, charge_dur: float, windup_dur: float, accent_col: Color) -> void:
	_is_telegraphing = true
	_telegraph_action = TelegraphAction.CHARGE
	_telegraph_timer = windup_dur
	_telegraph_duration = windup_dur
	_charge_dir = Vector3(dir.x, 0.0, dir.z).normalized()
	if _charge_dir.length_squared() < 0.01:
		_charge_dir = Vector3.FORWARD
	_charge_dur_total = charge_dur
	_charge_speed = distance / maxf(charge_dur, 0.1)
	visual_root.rotation.y = atan2(_charge_dir.x, _charge_dir.z)
	var lane_len: float = distance + boss_data.collision_radius
	var lane_width: float = boss_data.collision_radius * 2.0 + 0.4
	_spawn_telegraph_lane(global_position, _charge_dir, lane_len, lane_width, windup_dur, accent_col)


func _process_charge(delta: float, core: Node3D) -> void:
	_charge_timer -= delta
	velocity = Vector3(_charge_dir.x * _charge_speed, 0.0, _charge_dir.z * _charge_speed)
	move_and_slide()

	var hit_wall: bool = (
		(global_position.x >= ARENA_BOUND - 0.15 and _charge_dir.x > 0.1)
		or (global_position.x <= -ARENA_BOUND + 0.15 and _charge_dir.x < -0.1)
		or (global_position.z >= ARENA_BOUND - 0.15 and _charge_dir.z > 0.1)
		or (global_position.z <= -ARENA_BOUND + 0.15 and _charge_dir.z < -0.1)
	)
	global_position.x = clampf(global_position.x, -ARENA_BOUND, ARENA_BOUND)
	global_position.z = clampf(global_position.z, -ARENA_BOUND, ARENA_BOUND)
	global_position.y = MedievalLevelBuilder.get_ground_y(get_tree(), global_position.x, global_position.z)

	if boss_data.archetype == BossData.BossArchetype.HARVEST_WAGON:
		for node: Node in get_tree().get_nodes_in_group("destructible_camps"):
			if not is_instance_valid(node):
				continue
			var camp: Node3D = node as Node3D
			if camp != null and global_position.distance_to(camp.global_position) <= boss_data.collision_radius + 1.35:
				if camp.has_method("take_damage"):
					camp.call("take_damage", 220.0)
				_is_charging = false
				SoundManager.play_sfx("stone_crash", -1.5)
				EventBus.request_screen_shake.emit(0.48, 0.25)
				apply_stun(WAGON_CAMP_CRASH_STUN)
				return
		if hit_wall and _charge_timer < (_charge_dur_total - 0.12):
			_is_charging = false
			SoundManager.play_sfx("wood_splinter", -2.0)
			EventBus.request_screen_shake.emit(0.35, 0.20)
			apply_stun(WAGON_WALL_CRASH_STUN)
			return

	var nearest_part: BasePart = _find_nearest_attached_part()
	var hit_part_in_charge: bool = nearest_part != null and global_position.distance_to(nearest_part.global_position) <= boss_data.collision_radius + 1.15
	var hit_core_in_charge: bool = global_position.distance_to(core.global_position) <= boss_data.collision_radius + 1.35
	if hit_part_in_charge or hit_core_in_charge:
		_is_charging = false
		_hit_player_or_parts(core, _charge_dir, boss_data.special_damage)
		if _stagger_timer <= 0.0:
			_recovery_timer = _get_post_charge_recovery()
		return

	if _charge_timer <= 0.0:
		_is_charging = false
		VisualBuilder.spawn_burst_particles(get_tree().current_scene, global_position + Vector3(0.0, 0.4, 0.0), boss_data.primary_color, 8, 5.0, 0.16)
		_recovery_timer = _get_post_charge_recovery()


func _get_post_charge_recovery() -> float:
	if boss_data == null:
		return 0.75
	match boss_data.archetype:
		BossData.BossArchetype.HARVEST_WAGON:
			return WAGON_RECOVERY_DUR
		BossData.BossArchetype.SHIELD_COLOSSUS:
			return SHIELD_RECOVERY_DUR
		BossData.BossArchetype.FOREST_SAW:
			return SAW_RECOVERY_DUR
		_:
			return 0.75


func _start_pyro_volley(target_pos: Vector3) -> void:
	_is_telegraphing = true
	_telegraph_action = TelegraphAction.PYRO_VOLLEY
	_telegraph_timer = PYRO_WINDUP_DUR
	_telegraph_duration = PYRO_WINDUP_DUR
	_slam_target = target_pos
	SoundManager.play_sfx("fire_crackle", -2.5)
	_spawn_telegraph_circle(global_position, 2.6, PYRO_WINDUP_DUR, VisualBuilder.COL_FIRE_ORANGE)


func _execute_pyro_volley() -> void:
	var core: Node3D = _find_core()
	var target_pos: Vector3 = core.global_position if core != null else _slam_target
	var barrel_count: int = 4 if current_phase >= 2 else 3
	var barrel_rad: float = 3.2 if current_phase >= 2 else 2.9
	_lob_radial_boulders(target_pos, barrel_count, barrel_rad, 3.8, 4.8, true, true)

	var to_target: Vector3 = Vector3(target_pos.x - global_position.x, 0.0, target_pos.z - global_position.z)
	var base_dir: Vector3 = to_target.normalized() if to_target.length_squared() > 0.01 else Vector3.FORWARD
	var arrow_count: int = 5 if current_phase >= 2 else 3
	var spread_deg: float = 14.0
	var half_span: float = float(arrow_count - 1) * 0.5
	for i: int in range(arrow_count):
		var angle_rad: float = deg_to_rad((float(i) - half_span) * spread_deg)
		var arrow_dir: Vector3 = base_dir.rotated(Vector3.UP, angle_rad)
		var cfg: Dictionary = {
			"is_player": false,
			"origin": global_position + Vector3(0.0, 1.5, 0.0),
			"target_pos": global_position + arrow_dir * 20.0,
			"damage": boss_data.special_damage * 0.72,
			"speed": PYRO_ARROW_SPEED,
			"knockback": 5.5,
			"is_fire": true,
			"is_arrow": true,
			"aoe_radius": 0.0,
			"spawns_fire_zone": false,
			"arc_height": 0.0,
			"color": VisualBuilder.COL_FIRE_ORANGE
		}
		EventBus.spawn_projectile.emit(cfg)

	SoundManager.play_sfx("powder_boom", -3.5)
	VisualBuilder.spawn_burst_particles(get_tree().current_scene, global_position + Vector3(0.0, 2.1, 0.0), VisualBuilder.COL_FIRE_ORANGE, 14, 7.5, 0.22)
	_recovery_timer = PYRO_RECOVERY_DUR


func _start_shield_slam() -> void:
	var fwd: Vector3 = Vector3(sin(visual_root.rotation.y), 0.0, cos(visual_root.rotation.y))
	var center: Vector3 = global_position + fwd * 1.1
	center.x = clampf(center.x, -ARENA_BOUND, ARENA_BOUND)
	center.z = clampf(center.z, -ARENA_BOUND, ARENA_BOUND)
	_is_telegraphing = true
	_telegraph_action = TelegraphAction.SHIELD_SLAM
	_telegraph_timer = SHIELD_SLAM_WINDUP
	_telegraph_duration = SHIELD_SLAM_WINDUP
	_slam_target = center
	_slam_radius = SHIELD_SLAM_RADIUS
	SoundManager.play_sfx("iron_clank", -2.5)
	_spawn_telegraph_circle(_slam_target, _slam_radius, SHIELD_SLAM_WINDUP, VisualBuilder.COL_GOLD)


func _execute_shield_slam() -> void:
	VisualBuilder.spawn_shockwave_ring(get_tree().current_scene, _slam_target, _slam_radius, VisualBuilder.COL_GOLD, 0.45)
	VisualBuilder.spawn_burst_particles(get_tree().current_scene, _slam_target + Vector3(0.0, 0.4, 0.0), VisualBuilder.COL_GOLD, 16, 7.5, 0.22)
	SoundManager.play_sfx("stone_crash", -1.5)
	EventBus.request_screen_shake.emit(0.48, 0.24)
	_apply_aoe_hit(_slam_target, _slam_radius, boss_data.special_damage, false)
	_recovery_timer = SHIELD_RECOVERY_DUR


func _start_saw_whirl() -> void:
	_is_telegraphing = true
	_telegraph_action = TelegraphAction.SAW_WHIRL
	_telegraph_timer = SAW_WHIRL_WINDUP
	_telegraph_duration = SAW_WHIRL_WINDUP
	_slam_target = global_position
	_slam_radius = SAW_WHIRL_RADIUS
	SoundManager.play_sfx("iron_clank", -2.5)
	_spawn_telegraph_circle(global_position, _slam_radius, SAW_WHIRL_WINDUP, VisualBuilder.COL_FIRE_ORANGE)


func _execute_saw_whirl() -> void:
	VisualBuilder.spawn_shockwave_ring(get_tree().current_scene, global_position, _slam_radius, VisualBuilder.COL_GOLD, 0.42)
	VisualBuilder.spawn_burst_particles(get_tree().current_scene, global_position + Vector3(0.0, 1.0, 0.0), VisualBuilder.COL_FIRE_ORANGE, 18, 8.5, 0.22)
	SoundManager.play_sfx("wood_splinter", -1.5)
	SoundManager.play_sfx("iron_clank", -2.0)
	EventBus.request_screen_shake.emit(0.45, 0.22)
	_apply_aoe_hit(global_position, _slam_radius, boss_data.special_damage, false)

	for i: int in range(6):
		var ang: float = (float(i) / 6.0) * TAU
		var dir: Vector3 = Vector3(cos(ang), 0.0, sin(ang))
		var cfg: Dictionary = {
			"is_player": false,
			"origin": global_position + Vector3(0.0, 1.0, 0.0),
			"target_pos": global_position + dir * 18.0,
			"damage": boss_data.special_damage * 0.65,
			"speed": 15.5,
			"knockback": 6.5,
			"is_fire": false,
			"is_arrow": true,
			"aoe_radius": 0.0,
			"spawns_fire_zone": false,
			"arc_height": 0.0,
			"color": VisualBuilder.COL_OAK
		}
		EventBus.spawn_projectile.emit(cfg)

	if _stagger_timer <= 0.0:
		_recovery_timer = SAW_RECOVERY_DUR


func _start_telegraphed_leap(target_pos: Vector3) -> void:
	_is_telegraphing = true
	_telegraph_action = TelegraphAction.LEAP
	_telegraph_timer = GRANITE_LEAP_WINDUP
	_telegraph_duration = GRANITE_LEAP_WINDUP
	_leap_start = global_position
	var clamped_x: float = clampf(target_pos.x, -ARENA_BOUND, ARENA_BOUND)
	var clamped_z: float = clampf(target_pos.z, -ARENA_BOUND, ARENA_BOUND)
	_leap_target = Vector3(clamped_x, MedievalLevelBuilder.get_ground_y(get_tree(), clamped_x, clamped_z), clamped_z)
	_spawn_telegraph_circle(_leap_target, GRANITE_LEAP_RADIUS, GRANITE_LEAP_WINDUP + GRANITE_LEAP_FLIGHT, VisualBuilder.COL_CRIMSON)


func _process_leap(delta: float) -> void:
	_leap_elapsed += delta
	var t: float = clampf(_leap_elapsed / GRANITE_LEAP_FLIGHT, 0.0, 1.0)
	var pos: Vector3 = _leap_start.lerp(_leap_target, t)
	pos.y += sin(t * PI) * GRANITE_LEAP_ARC_HEIGHT
	global_position = pos
	if t >= 1.0:
		_is_leaping = false
		VisualBuilder.spawn_shockwave_ring(get_tree().current_scene, global_position, GRANITE_LEAP_RADIUS, VisualBuilder.COL_GRANITE, 0.45)
		VisualBuilder.spawn_debris_chunks(get_tree().current_scene, global_position + Vector3(0.0, 0.5, 0.0), MedievalMaterials.MatType.WEATHERED_STONE, 14, 7.5)
		SoundManager.play_sfx("stone_crash", -1.0)
		EventBus.request_hit_stop.emit(0.04)
		EventBus.request_screen_shake.emit(0.55, 0.28)
		var rock_count: int = 5 if current_phase >= 2 else 3
		_lob_radial_boulders(global_position, rock_count, 3.0, 5.2, 8.2, false, false)
		_apply_aoe_hit(global_position, GRANITE_LEAP_RADIUS, boss_data.special_damage, false)
		_recovery_timer = GRANITE_RECOVERY_DUR


func _start_granite_slam() -> void:
	_is_telegraphing = true
	_telegraph_action = TelegraphAction.GRANITE_SLAM
	_telegraph_timer = GRANITE_SLAM_WINDUP
	_telegraph_duration = GRANITE_SLAM_WINDUP
	_slam_target = global_position
	_slam_radius = GRANITE_SLAM_RADIUS
	SoundManager.play_sfx("stone_crash", -2.5)
	_spawn_telegraph_circle(global_position, _slam_radius, GRANITE_SLAM_WINDUP, VisualBuilder.COL_RUNE_BLUE)


func _execute_granite_slam() -> void:
	VisualBuilder.spawn_shockwave_ring(get_tree().current_scene, global_position, _slam_radius, VisualBuilder.COL_RUNE_BLUE, 0.5)
	VisualBuilder.spawn_debris_chunks(get_tree().current_scene, global_position + Vector3(0.0, 0.6, 0.0), MedievalMaterials.MatType.WEATHERED_STONE, 18, 8.5)
	SoundManager.play_sfx("powder_boom", -1.5)
	EventBus.request_hit_stop.emit(0.04)
	EventBus.request_screen_shake.emit(0.58, 0.30)
	_apply_aoe_hit(global_position, _slam_radius, boss_data.special_damage, false)
	_lob_radial_boulders(global_position, 6, 3.1, 4.8, 8.5, false, false)
	_recovery_timer = GRANITE_RECOVERY_DUR


func _apply_aoe_hit(center: Vector3, radius: float, dmg: float, is_fire: bool) -> void:
	var hit_part: BasePart = _find_nearest_attached_part()
	var hit_any_part: bool = false
	if hit_part != null and hit_part.global_position.distance_to(center) <= radius:
		var part_dir: Vector3 = Vector3(hit_part.global_position.x - center.x, 0.0, hit_part.global_position.z - center.z)
		var norm_dir: Vector3 = part_dir.normalized() if part_dir.length_squared() > 0.01 else Vector3.FORWARD
		_apply_part_hit(hit_part, norm_dir, dmg, is_fire)
		hit_any_part = true

	var core: Node3D = _find_core()
	if core != null and not hit_any_part and core.global_position.distance_to(center) <= radius:
		var kb: Vector3 = Vector3(core.global_position.x - center.x, 0.0, core.global_position.z - center.z)
		var kb_norm: Vector3 = kb.normalized() if kb.length_squared() > 0.01 else Vector3.FORWARD
		if core.has_method("take_damage"):
			core.call("take_damage", dmg, kb_norm * 12.0)


func _lob_radial_boulders(
	center_pos: Vector3,
	count: int,
	aoe_rad: float,
	min_ring_dist: float,
	max_ring_dist: float,
	burning: bool,
	include_center: bool
) -> void:
	var base_ang: float = randf() * TAU
	for i: int in range(count):
		var offset: Vector3 = Vector3.ZERO
		if not (include_center and i == 0):
			var ring_idx: int = (i - 1) if include_center else i
			var ring_total: int = maxi(count - 1, 1) if include_center else maxi(count, 1)
			var ang: float = base_ang + (float(ring_idx) / float(ring_total)) * TAU + randf_range(-0.18, 0.18)
			var dist: float = randf_range(min_ring_dist, max_ring_dist)
			offset = Vector3(cos(ang) * dist, 0.0, sin(ang) * dist)
		var tp: Vector3 = center_pos + offset
		tp.x = clampf(tp.x, -ARENA_BOUND, ARENA_BOUND)
		tp.z = clampf(tp.z, -ARENA_BOUND, ARENA_BOUND)
		var cfg: Dictionary = {
			"is_player": false,
			"origin": global_position + Vector3(0.0, 2.8, 0.0),
			"target_pos": tp,
			"damage": boss_data.special_damage,
			"speed": 11.5,
			"knockback": 10.0,
			"is_fire": burning,
			"is_arrow": false,
			"aoe_radius": aoe_rad,
			"spawns_fire_zone": burning,
			"arc_height": 7.2,
			"color": VisualBuilder.COL_FIRE_ORANGE if burning else VisualBuilder.COL_GRANITE
		}
		EventBus.spawn_projectile.emit(cfg)


func _lob_fire_barrels(center_pos: Vector3, count: int, aoe_rad: float = 3.2, burning: bool = true) -> void:
	for i: int in range(count):
		var offset: Vector3 = Vector3(randf_range(-4.8, 4.8), 0.0, randf_range(-4.8, 4.8))
		if i == 0:
			offset = Vector3.ZERO
		var tp: Vector3 = center_pos + offset
		var cfg: Dictionary = {
			"is_player": false,
			"origin": global_position + Vector3(0.0, 2.8, 0.0),
			"target_pos": tp,
			"damage": boss_data.special_damage,
			"speed": 11.5,
			"knockback": 10.0,
			"is_fire": burning,
			"is_arrow": false,
			"aoe_radius": aoe_rad,
			"spawns_fire_zone": burning,
			"arc_height": 7.5,
			"color": VisualBuilder.COL_FIRE_ORANGE if burning else VisualBuilder.COL_GRANITE
		}
		EventBus.spawn_projectile.emit(cfg)


func _ring_bell_summon() -> void:
	SoundManager.play_sfx("boss_horn", -2.0)
	VisualBuilder.spawn_shockwave_ring(get_tree().current_scene, global_position, 5.0, VisualBuilder.COL_GOLD, 0.45)
	var enemy_scene: PackedScene = load(BASE_ENEMY_SCENE_PATH) as PackedScene
	var foot_data: EnemyData = load(FOOTMAN_DATA_PATH) as EnemyData
	var arc_data: EnemyData = load(ARCHER_DATA_PATH) as EnemyData
	var enemies_container: Node = get_parent()
	if enemy_scene == null or enemies_container == null:
		return
	for i: int in range(3):
		var e: BaseEnemy = enemy_scene.instantiate() as BaseEnemy
		if e == null:
			continue
		e.configure(arc_data if i == 0 else foot_data, 1.0, 1.0)
		var ang: float = (float(i) / 3.0) * TAU
		var sp: Vector3 = global_position + Vector3(cos(ang) * 3.5, 0.0, sin(ang) * 3.5)
		enemies_container.add_child(e)
		e.global_position = Vector3(sp.x, MedievalLevelBuilder.get_ground_y(get_tree(), sp.x, sp.z), sp.z)


func _check_beam_hits(delta: float) -> void:
	_beam_tick_timer += delta
	if _beam_tick_timer < 0.45:
		return
	_beam_tick_timer = 0.0
	var core: Node3D = _find_core()
	if core == null:
		return
	var to_core: Vector3 = Vector3(core.global_position.x - global_position.x, 0.0, core.global_position.z - global_position.z)
	if to_core.length() > 9.0:
		return
	var beam_axis: Vector3 = _beams_pivot.global_transform.basis.x.normalized()
	var perp: float = absf(to_core.cross(beam_axis).y)
	if perp <= 1.25:
		_hit_player_or_parts(core, to_core.normalized(), boss_data.special_damage * 0.65, true)


func _fire_pod_bolts(target_pos: Vector3) -> void:
	for idx: int in range(_pod_nodes.size()):
		if idx >= _pod_hps.size() or _pod_hps[idx] <= 0.0:
			continue
		var pod: Node3D = _pod_nodes[idx]
		if pod != null and is_instance_valid(pod):
			var cfg: Dictionary = {
				"is_player": false,
				"origin": pod.global_position + Vector3(0.0, 0.5, 0.0),
				"target_pos": target_pos,
				"damage": boss_data.special_damage,
				"speed": 21.0,
				"knockback": 5.0,
				"is_fire": false,
				"is_arrow": true,
				"aoe_radius": 0.0,
				"spawns_fire_zone": false,
				"arc_height": 0.0,
				"color": VisualBuilder.COL_GOLD
			}
			EventBus.spawn_projectile.emit(cfg)


func _run_titan_special(core: Node3D, _dir_to_core: Vector3) -> void:
	if current_phase == 1:
		_titan_pull_loose_parts()
		_lob_fire_barrels(core.global_position, 3, 3.2, true)
	elif current_phase == 2:
		_titan_shrapnel_burst()
	else:
		_titan_pull_loose_parts()
		_titan_shrapnel_burst()
		_start_telegraphed_leap(core.global_position)


func _titan_pull_loose_parts() -> void:
	VisualBuilder.spawn_shockwave_ring(get_tree().current_scene, global_position, 9.0, VisualBuilder.COL_RUNE_BLUE, 0.5)
	var pulled: int = 0
	for node: Node in get_tree().get_nodes_in_group("loose_parts"):
		if not is_instance_valid(node):
			continue
		var part: BasePart = node as BasePart
		if part != null and part.global_position.distance_to(global_position) <= 12.0:
			VisualBuilder.spawn_burst_particles(get_tree().current_scene, part.global_position, VisualBuilder.COL_RUNE_BLUE, 8, 5.0, 0.16)
			part.queue_free()
			current_hp = minf(current_hp + 45.0, max_hp)
			pulled += 1
			if pulled >= 3:
				break


func _titan_shrapnel_burst() -> void:
	_spawn_telegraph_circle(global_position, 9.5, 0.8)
	var timer: SceneTreeTimer = get_tree().create_timer(0.8)
	timer.timeout.connect(func() -> void:
		if not is_instance_valid(self) or _is_dead:
			return
		SoundManager.play_sfx("shrapnel_blast", -2.0)
		VisualBuilder.spawn_shockwave_ring(get_tree().current_scene, global_position, 9.5, VisualBuilder.COL_RUNE_BLUE, 0.45)
		for i: int in range(8):
			var ang: float = (float(i) / 8.0) * TAU
			var dir: Vector3 = Vector3(cos(ang), 0.0, sin(ang))
			var cfg: Dictionary = {
				"is_player": false,
				"origin": global_position + Vector3(0.0, 1.0, 0.0),
				"target_pos": global_position + dir * 18.0,
				"damage": boss_data.special_damage * 0.8,
				"speed": 18.0,
				"knockback": 8.0,
				"is_fire": current_phase >= 3,
				"is_arrow": false,
				"aoe_radius": 0.0,
				"spawns_fire_zone": false,
				"arc_height": 0.0,
				"color": VisualBuilder.COL_RUNE_BLUE
			}
			EventBus.spawn_projectile.emit(cfg)
	)


func _hit_player_or_parts(core: Node3D, dir: Vector3, dmg: float, is_fire: bool = false) -> void:
	var hit_part: BasePart = _find_nearest_attached_part()
	if hit_part != null and hit_part.global_position.distance_to(global_position) <= boss_data.collision_radius + 2.2:
		_apply_part_hit(hit_part, dir, dmg, is_fire)
	elif core.has_method("take_damage"):
		core.call("take_damage", dmg, dir * 11.0)


func _apply_part_hit(hit_part: BasePart, dir: Vector3, dmg: float, is_fire: bool) -> void:
	var part_dmg: float = dmg
	if boss_data.archetype == BossData.BossArchetype.FOREST_SAW and hit_part.part_data != null:
		if hit_part.part_data.category == PartData.PartCategory.WOOD:
			part_dmg *= 3.0
		elif hit_part.part_data.category == PartData.PartCategory.STONE:
			_is_charging = false
			apply_stun(SAW_STONE_JAM_STUN)
			SoundManager.play_sfx("iron_clank", -1.0)
			SoundManager.play_sfx("stone_crash", -2.0)
			VisualBuilder.spawn_burst_particles(get_tree().current_scene, hit_part.global_position, VisualBuilder.COL_GOLD, 16, 8.5, 0.22)
			take_damage(SAW_STONE_SELF_DAMAGE, -dir * 5.0, false)
	hit_part.take_damage(part_dmg, is_fire, false)


func _find_nearest_attached_part() -> BasePart:
	var best: BasePart = null
	var best_sq: float = 16.0
	for node: Node in get_tree().get_nodes_in_group("attached_parts"):
		if not is_instance_valid(node):
			continue
		var part: BasePart = node as BasePart
		if part == null:
			continue
		var dsq: float = part.global_position.distance_squared_to(global_position)
		if dsq < best_sq:
			best_sq = dsq
			best = part
	return best


func apply_impale(duration: float) -> void:
	_impale_timer = maxf(_impale_timer, duration)


func _is_boss_one_to_five() -> bool:
	if boss_data == null:
		return false
	return boss_data.archetype == BossData.BossArchetype.HARVEST_WAGON \
		or boss_data.archetype == BossData.BossArchetype.PYRO_CART \
		or boss_data.archetype == BossData.BossArchetype.SHIELD_COLOSSUS \
		or boss_data.archetype == BossData.BossArchetype.FOREST_SAW \
		or boss_data.archetype == BossData.BossArchetype.GRANITE_BREAKER


func apply_stun(duration: float) -> void:
	if _is_dead or boss_data == null or duration <= 0.0:
		return
	if _is_boss_one_to_five():
		if not _is_leaping:
			_is_telegraphing = false
			_telegraph_action = TelegraphAction.NONE
			_telegraph_timer = 0.0
			_is_charging = false
			_clear_active_telegraphs()
		_stagger_timer = maxf(_stagger_timer, duration)
		_recovery_timer = 0.0
		VisualBuilder.flash_node_meshes(visual_root, 0.16)
		VisualBuilder.spawn_burst_particles(get_tree().current_scene, global_position + Vector3(0.0, STUN_STARS_HEIGHT, 0.0), VisualBuilder.COL_GOLD, 14, 7.0, 0.22)
		if _stun_stars_pivot != null and is_instance_valid(_stun_stars_pivot):
			_stun_stars_pivot.visible = true
	else:
		_stagger_timer = maxf(_stagger_timer, duration)
		VisualBuilder.flash_node_meshes(visual_root, 0.14)


func on_shrapnel_hit() -> void:
	if _is_dead or boss_data == null:
		return
	if boss_data.archetype == BossData.BossArchetype.SHIELD_COLOSSUS:
		var was_staggered: bool = _stagger_timer > 0.0
		apply_stun(SHIELD_SHRAPNEL_STUN_DURATION)
		if not was_staggered:
			SoundManager.play_sfx("iron_clank", -1.0)
			SoundManager.play_sfx("stone_crash", -2.0)
			VisualBuilder.spawn_shockwave_ring(get_tree().current_scene, global_position, 4.0, VisualBuilder.COL_GOLD, 0.35)
	elif _is_boss_one_to_five():
		if (_is_telegraphing or _is_charging) and not _is_leaping:
			apply_stun(SHRAPNEL_INTERRUPT_STUN_DURATION)
			SoundManager.play_sfx("stone_crash", -2.5)
		else:
			VisualBuilder.flash_node_meshes(visual_root, 0.12)
	_damage_pods(80.0)


func take_damage(amount: float, knockback: Vector3 = Vector3.ZERO, is_fire: bool = false) -> void:
	if _is_dead or boss_data == null:
		return

	var final_dmg: float = amount
	var was_blocked: bool = false
	var is_crit_hit: bool = false

	if boss_data.archetype == BossData.BossArchetype.SHIELD_COLOSSUS:
		if _stagger_timer > 0.0:
			final_dmg *= SHIELD_BREAK_DAMAGE_MULT
			is_crit_hit = true
		elif _recovery_timer <= 0.0:
			var fwd: Vector3 = Vector3(sin(visual_root.rotation.y), 0.0, cos(visual_root.rotation.y))
			var to_attacker: Vector3 = Vector3.ZERO
			if knockback.length_squared() > 0.01:
				to_attacker = Vector3(-knockback.x, 0.0, -knockback.z).normalized()
			else:
				var core: Node3D = _find_core()
				if core != null:
					to_attacker = Vector3(core.global_position.x - global_position.x, 0.0, core.global_position.z - global_position.z).normalized()
			if to_attacker.length_squared() > 0.01 and fwd.dot(to_attacker) > SHIELD_BLOCK_DOT_THRESHOLD:
				if amount >= SHIELD_HEAVY_BREAK_THRESHOLD:
					apply_stun(2.0)
					final_dmg *= 1.15
					is_crit_hit = true
					SoundManager.play_sfx("iron_clank", -1.0)
					SoundManager.play_sfx("stone_crash", -2.0)
				else:
					final_dmg *= SHIELD_BLOCK_DAMAGE_MULT
					was_blocked = true
					var spark_pos: Vector3 = global_position + fwd * 1.45 + Vector3(0.0, 1.35, 0.0)
					VisualBuilder.spawn_burst_particles(get_tree().current_scene, spark_pos, VisualBuilder.COL_GOLD, 8, 6.5, 0.16)
					if _shield_clank_cd <= 0.0:
						_shield_clank_cd = SHIELD_CLANK_COOLDOWN
						SoundManager.play_sfx("iron_clank", -2.5)

	if boss_data.archetype == BossData.BossArchetype.TWIN_TOWERS:
		if _twin_partner_ref != null and is_instance_valid(_twin_partner_ref) and not _twin_partner_ref._is_dead:
			final_dmg *= 0.50

	if boss_data.archetype == BossData.BossArchetype.IRON_TRAIN and amount >= 22.0:
		_damage_pods(amount * 0.45)

	current_hp = maxf(current_hp - final_dmg, 0.0)
	_knockback_vel += Vector3(knockback.x, 0.0, knockback.z) * (0.06 if was_blocked else 0.18)

	if is_fire:
		_burn_timer = 3.5

	if not was_blocked:
		VisualBuilder.flash_node_meshes(visual_root, 0.08)

	var dmg_col: Color = Color(0.68, 0.74, 0.84, 1.0) if was_blocked else (VisualBuilder.COL_GOLD if is_crit_hit else Color(1.0, 0.88, 0.72, 1.0))
	EventBus.spawn_damage_number.emit(global_position + Vector3(0.0, 1.4, 0.0), final_dmg, dmg_col, (final_dmg >= 45.0 or is_crit_hit) and not was_blocked)

	_update_phase()
	EventBus.boss_hp_changed.emit(current_hp, max_hp, current_phase, boss_data.phase_count)

	if current_hp <= 0.0:
		_die()


func _damage_pods(dmg: float) -> void:
	if boss_data == null or boss_data.archetype != BossData.BossArchetype.IRON_TRAIN:
		return
	for i: int in range(_pod_hps.size()):
		if _pod_hps[i] <= 0.0:
			continue
		_pod_hps[i] -= dmg
		if _pod_hps[i] <= 0.0:
			if i < _pod_nodes.size() and is_instance_valid(_pod_nodes[i]):
				var ppos: Vector3 = _pod_nodes[i].global_position
				_pod_nodes[i].visible = false
				VisualBuilder.spawn_burst_particles(get_tree().current_scene, ppos, VisualBuilder.COL_GOLD, 16, 8.0, 0.24)
				var ballista_res: PartData = load(BALLISTA_PART_PATH) as PartData
				if ballista_res != null:
					EventBus.spawn_loose_part.emit(ballista_res, ppos, Vector3(randf_range(-4.0, 4.0), 0.0, randf_range(-4.0, 4.0)))
			current_hp = maxf(current_hp - 180.0, 10.0)
		break


func _update_phase() -> void:
	if boss_data.phase_count <= 1:
		return
	var prev_phase: int = current_phase
	var ratio: float = current_hp / maxf(max_hp, 1.0)
	if boss_data.phase_count == 3:
		current_phase = 3 if ratio <= 0.34 else (2 if ratio <= 0.67 else 1)
	else:
		current_phase = 2 if ratio <= 0.50 else 1

	if current_phase > prev_phase:
		VisualBuilder.flash_node_meshes(visual_root, 0.16)
		VisualBuilder.spawn_shockwave_ring(get_tree().current_scene, global_position, 5.5, boss_data.accent_color, 0.45)
		VisualBuilder.spawn_burst_particles(get_tree().current_scene, global_position + Vector3(0.0, 1.5, 0.0), boss_data.accent_color, 18, 8.0, 0.24)
		SoundManager.play_sfx("boss_horn", -2.5)
		if _is_boss_one_to_five():
			_special_timer = minf(_special_timer, 1.0)


func _process_burn(delta: float) -> void:
	if _burn_timer <= 0.0:
		return
	_burn_timer = maxf(_burn_timer - delta, 0.0)
	_burn_tick += delta
	if _burn_tick >= 0.5:
		_burn_tick = 0.0
		current_hp = maxf(current_hp - 4.0, 0.0)
		EventBus.boss_hp_changed.emit(current_hp, max_hp, current_phase, boss_data.phase_count)
		if current_hp <= 0.0:
			_die()


func _die() -> void:
	if _is_dead:
		return
	_is_dead = true
	_is_telegraphing = false
	_telegraph_action = TelegraphAction.NONE
	_is_charging = false
	_is_leaping = false
	_clear_active_telegraphs()

	if _tether_mesh != null and is_instance_valid(_tether_mesh):
		_tether_mesh.queue_free()

	var fx_parent: Node = get_tree().current_scene if get_tree() != null else null
	if fx_parent != null:
		VisualBuilder.spawn_shockwave_ring(fx_parent, global_position, 8.5, VisualBuilder.COL_GOLD, 0.55)
		VisualBuilder.spawn_debris_chunks(fx_parent, global_position + Vector3(0.0, 1.0, 0.0), MedievalMaterials.MatType.FORGED_IRON, 24, 10.0)
	SoundManager.play_sfx("powder_boom", -1.0)
	EventBus.request_hit_stop.emit(0.05)
	EventBus.request_screen_shake.emit(0.65, 0.35)
	EventBus.spawn_rune_shard.emit(global_position, 60)

	var bname: String = boss_data.boss_name if boss_data != null else "Boss"
	remove_from_group("bosses")
	remove_from_group("enemies")
	EventBus.boss_defeated.emit(bname)
	queue_free()


func _exit_tree() -> void:
	_clear_active_telegraphs()


func _clear_active_telegraphs() -> void:
	for node: Node3D in _active_telegraphs:
		if node != null and is_instance_valid(node):
			node.queue_free()
	_active_telegraphs.clear()


func _cleanup_telegraph_node(node: Node3D) -> void:
	_active_telegraphs.erase(node)
	if node != null and is_instance_valid(node):
		node.queue_free()


func _spawn_telegraph_circle(pos: Vector3, radius: float, duration: float, accent_color: Color = VisualBuilder.COL_CRIMSON) -> void:
	var fx_parent: Node = get_tree().current_scene if get_tree() != null else null
	if fx_parent == null:
		return

	var root: Node3D = Node3D.new()
	fx_parent.add_child(root)
	var gy: float = MedievalLevelBuilder.get_ground_y(get_tree(), pos.x, pos.z)
	root.global_position = Vector3(pos.x, gy + TELEGRAPH_GROUND_OFFSET, pos.z)
	_active_telegraphs.append(root)

	var base_disc: MeshInstance3D = MeshInstance3D.new()
	var base_cyl: CylinderMesh = CylinderMesh.new()
	base_cyl.top_radius = radius
	base_cyl.bottom_radius = radius
	base_cyl.height = 0.04
	base_cyl.radial_segments = 28
	base_disc.mesh = base_cyl
	base_disc.material_override = VisualBuilder.make_material(accent_color, 0.9, 0.0, 0.4, TELEGRAPH_BASE_ALPHA)
	base_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(base_disc)

	var rim: MeshInstance3D = MeshInstance3D.new()
	var torus: TorusMesh = TorusMesh.new()
	torus.inner_radius = maxf(radius - 0.16, 0.05)
	torus.outer_radius = radius
	torus.rings = 28
	torus.ring_segments = 4
	rim.mesh = torus
	rim.scale = Vector3(1.0, 0.28, 1.0)
	rim.position = Vector3(0.0, 0.02, 0.0)
	rim.material_override = VisualBuilder.make_material(accent_color, 1.8, 0.0, 0.3, TELEGRAPH_RIM_ALPHA)
	rim.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(rim)

	var fill_disc: MeshInstance3D = MeshInstance3D.new()
	var fill_cyl: CylinderMesh = CylinderMesh.new()
	fill_cyl.top_radius = radius
	fill_cyl.bottom_radius = radius
	fill_cyl.height = 0.05
	fill_cyl.radial_segments = 28
	fill_disc.mesh = fill_cyl
	var fill_mat: StandardMaterial3D = VisualBuilder.make_material(accent_color, 1.4, 0.0, 0.35, TELEGRAPH_FILL_ALPHA)
	fill_disc.material_override = fill_mat
	fill_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fill_disc.position = Vector3(0.0, 0.01, 0.0)
	fill_disc.scale = Vector3(0.05, 1.0, 0.05)
	root.add_child(fill_disc)

	var tw: Tween = root.create_tween()
	tw.set_parallel(true)
	tw.tween_property(fill_disc, "scale", Vector3(1.0, 1.0, 1.0), duration).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	tw.tween_property(fill_mat, "emission_energy_multiplier", 2.2, duration)
	tw.chain().tween_callback(_cleanup_telegraph_node.bind(root))


func _spawn_telegraph_lane(
	origin: Vector3,
	dir: Vector3,
	length: float,
	width: float,
	duration: float,
	accent_color: Color = VisualBuilder.COL_CRIMSON
) -> void:
	var fx_parent: Node = get_tree().current_scene if get_tree() != null else null
	if fx_parent == null:
		return

	var lane_root: Node3D = Node3D.new()
	fx_parent.add_child(lane_root)
	var mid: Vector3 = origin + dir * (length * 0.5)
	var gy: float = maxf(
		MedievalLevelBuilder.get_ground_y(get_tree(), origin.x, origin.z),
		MedievalLevelBuilder.get_ground_y(get_tree(), mid.x, mid.z)
	)
	lane_root.global_position = Vector3(origin.x, gy + TELEGRAPH_GROUND_OFFSET, origin.z)
	lane_root.rotation.y = atan2(dir.x, dir.z)
	_active_telegraphs.append(lane_root)

	var base_box: MeshInstance3D = MeshInstance3D.new()
	var base_mesh: BoxMesh = BoxMesh.new()
	base_mesh.size = Vector3(width, 0.04, length)
	base_box.mesh = base_mesh
	base_box.position = Vector3(0.0, 0.0, length * 0.5)
	base_box.material_override = VisualBuilder.make_material(accent_color, 0.9, 0.0, 0.4, TELEGRAPH_BASE_ALPHA)
	base_box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lane_root.add_child(base_box)

	var rim_mat: StandardMaterial3D = VisualBuilder.make_material(accent_color, 1.8, 0.0, 0.3, TELEGRAPH_RIM_ALPHA)
	for side_x: float in [-width * 0.5, width * 0.5]:
		var rail: MeshInstance3D = MeshInstance3D.new()
		var rail_mesh: BoxMesh = BoxMesh.new()
		rail_mesh.size = Vector3(0.14, 0.06, length)
		rail.mesh = rail_mesh
		rail.position = Vector3(side_x, 0.02, length * 0.5)
		rail.material_override = rim_mat
		rail.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lane_root.add_child(rail)

	var cap: MeshInstance3D = MeshInstance3D.new()
	var cap_mesh: BoxMesh = BoxMesh.new()
	cap_mesh.size = Vector3(width + 0.14, 0.06, 0.16)
	cap.mesh = cap_mesh
	cap.position = Vector3(0.0, 0.02, length)
	cap.material_override = rim_mat
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lane_root.add_child(cap)

	var fill_pivot: Node3D = Node3D.new()
	fill_pivot.scale = Vector3(1.0, 1.0, 0.04)
	lane_root.add_child(fill_pivot)

	var fill_box: MeshInstance3D = MeshInstance3D.new()
	var fill_mesh: BoxMesh = BoxMesh.new()
	fill_mesh.size = Vector3(width * 0.92, 0.05, length)
	fill_box.mesh = fill_mesh
	fill_box.position = Vector3(0.0, 0.01, length * 0.5)
	var fill_mat: StandardMaterial3D = VisualBuilder.make_material(accent_color, 1.4, 0.0, 0.35, TELEGRAPH_FILL_ALPHA)
	fill_box.material_override = fill_mat
	fill_box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fill_pivot.add_child(fill_box)

	var tw: Tween = lane_root.create_tween()
	tw.set_parallel(true)
	tw.tween_property(fill_pivot, "scale:z", 1.0, duration).set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_SINE)
	tw.tween_property(fill_mat, "emission_energy_multiplier", 2.2, duration)
	tw.chain().tween_callback(_cleanup_telegraph_node.bind(lane_root))


func _find_core() -> Node3D:
	var cores: Array[Node] = get_tree().get_nodes_in_group("player_core")
	if cores.is_empty():
		return null
	if is_instance_valid(cores[0]):
		return cores[0] as Node3D
	return null
