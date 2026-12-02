class_name BossController
extends CharacterBody3D

## Steuert alle 10 mechanisch einzigartigen Bosskaempfe mit klaren Boden-Telegraphen und Phasen.

const ARENA_BOUND: float = 27.5
const FOOTMAN_DATA_PATH: String = "res://enemies/data/footman.tres"
const ARCHER_DATA_PATH: String = "res://enemies/data/archer.tres"
const BALLISTA_PART_PATH: String = "res://parts/resources/ballista.tres"
const BASE_ENEMY_SCENE_PATH: String = "res://enemies/BaseEnemy.tscn"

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

var _special_timer: float = 2.6
var _contact_cd: float = 0.0
var _stagger_timer: float = 0.0
var _impale_timer: float = 0.0
var _burn_timer: float = 0.0
var _burn_tick: float = 0.0
var _oil_trail_timer: float = 0.0
var _beam_tick_timer: float = 0.0

var _is_charging: bool = false
var _is_telegraphing: bool = false
var _charge_dir: Vector3 = Vector3.FORWARD
var _charge_timer: float = 0.0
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
	_spin_pivot = parts_dict.get("spin", null) as Node3D
	_beams_pivot = parts_dict.get("beams", null) as Node3D
	_orbit_pivot = parts_dict.get("orbit", null) as Node3D
	var raw_pods: Variant = parts_dict.get("pods", [])
	if raw_pods is Array:
		for p: Variant in raw_pods as Array:
			var pod: Node3D = p as Node3D
			if pod != null:
				_pod_nodes.append(pod)

	if boss_data.archetype == BossData.BossArchetype.TWIN_TOWERS and not is_twin_partner:
		_build_twin_tether()

	_special_timer = maxf(boss_data.special_cooldown * 0.6, 1.5)
	if not is_twin_partner:
		var title_suffix: String = boss_data.boss_title
		EventBus.boss_spawned.emit(boss_data.boss_name, title_suffix, max_hp, boss_data.phase_count)
		EventBus.boss_hp_changed.emit(current_hp, max_hp, current_phase, boss_data.phase_count)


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
	_impale_timer = maxf(_impale_timer - delta, 0.0)
	_process_burn(delta)

	if _spin_pivot != null and is_instance_valid(_spin_pivot):
		_spin_pivot.rotate_y(delta * 8.5)
	if _beams_pivot != null and is_instance_valid(_beams_pivot):
		_beams_pivot.rotate_y(delta * (1.35 if current_phase >= 2 else 0.95))
		_check_beam_hits(delta)
	if _orbit_pivot != null and is_instance_valid(_orbit_pivot):
		_orbit_pivot.rotate_y(delta * 1.8)

	_update_twin_state()

	var core: Node3D = _find_core()
	if core == null:
		return

	if _is_leaping:
		_process_leap(delta)
		return

	if _is_charging:
		_process_charge(delta, core)
		return

	var to_core: Vector3 = Vector3(core.global_position.x - global_position.x, 0.0, core.global_position.z - global_position.z)
	var dist_to_core: float = to_core.length()
	var dir_to_core: Vector3 = to_core.normalized() if dist_to_core > 0.01 else Vector3.FORWARD

	if _stagger_timer <= 0.0 and not _is_telegraphing:
		_special_timer -= delta
		if _special_timer <= 0.0:
			var cd_scale: float = 0.72 if (_is_enraged or current_phase >= 2) else 1.0
			_special_timer = boss_data.special_cooldown * cd_scale
			_trigger_archetype_special(core, dir_to_core)

	var move_dir: Vector3 = Vector3.ZERO
	if _stagger_timer <= 0.0 and not _is_telegraphing:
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

	if dir_to_core.length_squared() > 0.01 and not _is_telegraphing:
		var turn_rate: float = 2.4 if boss_data.archetype == BossData.BossArchetype.SHIELD_COLOSSUS else 5.5
		visual_root.rotation.y = lerp_angle(visual_root.rotation.y, atan2(dir_to_core.x, dir_to_core.z), minf(delta * turn_rate, 1.0))

	if boss_data.archetype == BossData.BossArchetype.PYRO_CART:
		_oil_trail_timer += delta
		if _oil_trail_timer >= 0.9:
			_oil_trail_timer = 0.0
			EventBus.spawn_fire_zone.emit(global_position, 2.2, 4.0, 10.0)

	if _contact_cd <= 0.0 and dist_to_core <= boss_data.collision_radius + 1.35:
		_contact_cd = 1.0
		_hit_player_or_parts(core, dir_to_core, boss_data.contact_damage)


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
		BossData.BossArchetype.HARVEST_WAGON, BossData.BossArchetype.SHIELD_COLOSSUS, BossData.BossArchetype.FOREST_SAW:
			_start_telegraphed_charge(dir_to_core)
		BossData.BossArchetype.PYRO_CART:
			_lob_fire_barrels(core.global_position, 3)
		BossData.BossArchetype.GRANITE_BREAKER:
			_start_telegraphed_leap(core.global_position)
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


func _start_telegraphed_charge(dir: Vector3) -> void:
	_is_telegraphing = true
	_charge_dir = dir
	visual_root.rotation.y = atan2(dir.x, dir.z)
	_spawn_telegraph_lane(global_position, dir, 15.0, 2.4, 0.85)
	var timer: SceneTreeTimer = get_tree().create_timer(0.85)
	timer.timeout.connect(func() -> void:
		if not is_instance_valid(self) or _is_dead:
			return
		_is_telegraphing = false
		_is_charging = true
		_charge_timer = 0.72
	)


func _process_charge(delta: float, core: Node3D) -> void:
	_charge_timer -= delta
	var charge_speed: float = boss_data.move_speed * 3.1
	velocity = Vector3(_charge_dir.x * charge_speed, 0.0, _charge_dir.z * charge_speed)
	move_and_slide()
	global_position.x = clampf(global_position.x, -ARENA_BOUND, ARENA_BOUND)
	global_position.z = clampf(global_position.z, -ARENA_BOUND, ARENA_BOUND)
	global_position.y = MedievalLevelBuilder.get_ground_y(get_tree(), global_position.x, global_position.z)

	if boss_data.archetype == BossData.BossArchetype.HARVEST_WAGON:
		for node: Node in get_tree().get_nodes_in_group("destructible_camps"):
			if not is_instance_valid(node):
				continue
			var camp: Node3D = node as Node3D
			if camp != null and global_position.distance_to(camp.global_position) <= 2.8:
				if camp.has_method("take_damage"):
					camp.call("take_damage", 200.0)
				_is_charging = false
				_stagger_timer = 1.4
				EventBus.request_screen_shake.emit(0.45, 0.25)
				return

	if global_position.distance_to(core.global_position) <= boss_data.collision_radius + 1.4:
		_hit_player_or_parts(core, _charge_dir, boss_data.special_damage)
		_is_charging = false
		return

	if _charge_timer <= 0.0:
		_is_charging = false


func _start_telegraphed_leap(target_pos: Vector3) -> void:
	_is_telegraphing = true
	_leap_start = global_position
	_leap_target = Vector3(clampf(target_pos.x, -ARENA_BOUND, ARENA_BOUND), MedievalLevelBuilder.get_ground_y(get_tree(), target_pos.x, target_pos.z), clampf(target_pos.z, -ARENA_BOUND, ARENA_BOUND))
	_spawn_telegraph_circle(_leap_target, 5.2, 0.9)
	var timer: SceneTreeTimer = get_tree().create_timer(0.9)
	timer.timeout.connect(func() -> void:
		if not is_instance_valid(self) or _is_dead:
			return
		_is_telegraphing = false
		_is_leaping = true
		_leap_elapsed = 0.0
	)


func _process_leap(delta: float) -> void:
	_leap_elapsed += delta
	var dur: float = 0.65
	var t: float = clampf(_leap_elapsed / dur, 0.0, 1.0)
	var pos: Vector3 = _leap_start.lerp(_leap_target, t)
	pos.y += sin(t * PI) * 7.5
	global_position = pos
	if t >= 1.0:
		_is_leaping = false
		VisualBuilder.spawn_shockwave_ring(get_tree().current_scene, global_position, 5.5, VisualBuilder.COL_GRANITE, 0.45)
		SoundManager.play_sfx("stone_crash", -1.0)
		EventBus.request_hit_stop.emit(0.04)
		EventBus.request_screen_shake.emit(0.55, 0.28)
		_lob_fire_barrels(global_position, 3, 3.2, false)
		var core: Node3D = _find_core()
		if core != null and global_position.distance_to(core.global_position) <= 5.2:
			var kb: Vector3 = (core.global_position - global_position).normalized()
			_hit_player_or_parts(core, kb, boss_data.special_damage)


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


func _run_titan_special(core: Node3D, dir_to_core: Vector3) -> void:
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
		var part_dmg: float = dmg
		if boss_data.archetype == BossData.BossArchetype.FOREST_SAW and hit_part.part_data != null:
			if hit_part.part_data.category == PartData.PartCategory.WOOD:
				part_dmg *= 3.0
			elif hit_part.part_data.category == PartData.PartCategory.STONE:
				_stagger_timer = 1.5
				take_damage(45.0, -dir * 4.0, false)
		hit_part.take_damage(part_dmg, is_fire, false)
	elif core.has_method("take_damage"):
		core.call("take_damage", dmg, dir * 11.0)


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


func on_shrapnel_hit() -> void:
	if boss_data != null and boss_data.archetype == BossData.BossArchetype.SHIELD_COLOSSUS:
		_stagger_timer = 3.5
		VisualBuilder.flash_node_meshes(visual_root, 0.16)
	_damage_pods(80.0)


func take_damage(amount: float, knockback: Vector3 = Vector3.ZERO, is_fire: bool = false) -> void:
	if _is_dead or boss_data == null:
		return

	var final_dmg: float = amount
	if boss_data.archetype == BossData.BossArchetype.SHIELD_COLOSSUS and _stagger_timer <= 0.0:
		var fwd: Vector3 = Vector3(sin(visual_root.rotation.y), 0.0, cos(visual_root.rotation.y))
		var core: Node3D = _find_core()
		if core != null:
			var to_attacker: Vector3 = Vector3(core.global_position.x - global_position.x, 0.0, core.global_position.z - global_position.z).normalized()
			if fwd.dot(to_attacker) > 0.25:
				final_dmg *= 0.15

	if boss_data.archetype == BossData.BossArchetype.TWIN_TOWERS:
		if _twin_partner_ref != null and is_instance_valid(_twin_partner_ref) and not _twin_partner_ref._is_dead:
			final_dmg *= 0.50

	if boss_data.archetype == BossData.BossArchetype.IRON_TRAIN and amount >= 22.0:
		_damage_pods(amount * 0.45)

	current_hp = maxf(current_hp - final_dmg, 0.0)
	_knockback_vel += Vector3(knockback.x, 0.0, knockback.z) * 0.18

	if is_fire:
		_burn_timer = 3.5

	VisualBuilder.flash_node_meshes(visual_root, 0.08)
	EventBus.spawn_damage_number.emit(global_position + Vector3(0.0, 1.4, 0.0), final_dmg, Color(1.0, 0.88, 0.72, 1.0), final_dmg >= 45.0)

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
	var ratio: float = current_hp / maxf(max_hp, 1.0)
	if boss_data.phase_count == 3:
		current_phase = 3 if ratio <= 0.34 else (2 if ratio <= 0.67 else 1)
	else:
		current_phase = 2 if ratio <= 0.50 else 1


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
	if _tether_mesh != null and is_instance_valid(_tether_mesh):
		_tether_mesh.queue_free()

	var fx_parent: Node = get_tree().current_scene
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


func _spawn_telegraph_circle(pos: Vector3, radius: float, duration: float) -> void:
	var fx_parent: Node = get_tree().current_scene
	if fx_parent == null:
		return
	var disc: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = CylinderMesh.new()
	cyl.top_radius = radius
	cyl.bottom_radius = radius
	cyl.height = 0.06
	cyl.radial_segments = 24
	disc.mesh = cyl
	disc.material_override = VisualBuilder.make_material(VisualBuilder.COL_CRIMSON, 1.3, 0.0, 0.4, 0.34)
	disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx_parent.add_child(disc)
	disc.global_position = Vector3(pos.x, MedievalLevelBuilder.get_ground_y(get_tree(), pos.x, pos.z) + 0.14, pos.z)
	var tw: Tween = disc.create_tween()
	tw.tween_interval(duration)
	tw.tween_callback(disc.queue_free)


func _spawn_telegraph_lane(origin: Vector3, dir: Vector3, length: float, width: float, duration: float) -> void:
	var fx_parent: Node = get_tree().current_scene
	if fx_parent == null:
		return
	var lane: MeshInstance3D = MeshInstance3D.new()
	var box: BoxMesh = BoxMesh.new()
	box.size = Vector3(width, 0.06, length)
	lane.mesh = box
	lane.material_override = VisualBuilder.make_material(VisualBuilder.COL_CRIMSON, 1.3, 0.0, 0.4, 0.34)
	lane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	fx_parent.add_child(lane)
	var mid: Vector3 = origin + dir * (length * 0.5)
	lane.global_position = Vector3(mid.x, MedievalLevelBuilder.get_ground_y(get_tree(), mid.x, mid.z) + 0.14, mid.z)
	lane.rotation.y = atan2(dir.x, dir.z)
	var tw: Tween = lane.create_tween()
	tw.tween_interval(duration)
	tw.tween_callback(lane.queue_free)


func _find_core() -> Node3D:
	var cores: Array[Node] = get_tree().get_nodes_in_group("player_core")
	if cores.is_empty():
		return null
	return cores[0] as Node3D
