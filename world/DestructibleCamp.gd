class_name DestructibleCamp
extends StaticBody3D

## Zerstoerbare mittelalterliche Dorf- & Lagerstruktur (Haus, Windmuehle, Scheune, Marktstand, Zaun, Turm).

enum StructureType {
	TENT_CAMP,
	HALF_TIMBER_HOUSE,
	BARN,
	WINDMILL,
	MARKET_STALL,
	WOOD_FENCE,
	WATCHTOWER,
	BARRICADE,
	CART,
	STONE_WELL
}

const PART_DROP_PATHS: Array[String] = [
	"res://parts/resources/wood_palisade.tres",
	"res://parts/resources/wood_shield.tres",
	"res://parts/resources/castle_merlon.tres",
	"res://parts/resources/millstone.tres",
	"res://parts/resources/ballista.tres",
	"res://parts/resources/catapult.tres",
	"res://parts/resources/spear_barricade.tres",
	"res://parts/resources/pitch_cauldron.tres",
	"res://parts/resources/windmill_blade.tres",
	"res://parts/resources/iron_ram.tres",
	"res://parts/resources/rune_crystal.tres",
	"res://parts/resources/powder_barrel.tres"
]

const WOOD_DROP_PATHS: Array[String] = [
	"res://parts/resources/wood_palisade.tres",
	"res://parts/resources/wood_shield.tres",
	"res://parts/resources/spear_barricade.tres",
	"res://parts/resources/ballista.tres"
]

const STONE_DROP_PATHS: Array[String] = [
	"res://parts/resources/castle_merlon.tres",
	"res://parts/resources/millstone.tres",
	"res://parts/resources/catapult.tres"
]

const WINDMILL_DROP_PATHS: Array[String] = [
	"res://parts/resources/windmill_blade.tres",
	"res://parts/resources/windmill_blade.tres",
	"res://parts/resources/millstone.tres",
	"res://parts/resources/millstone.tres",
	"res://parts/resources/wood_palisade.tres"
]

const WATCHTOWER_DROP_PATHS: Array[String] = [
	"res://parts/resources/ballista.tres",
	"res://parts/resources/iron_ram.tres",
	"res://parts/resources/castle_merlon.tres",
	"res://parts/resources/spear_barricade.tres"
]

const MARKET_DROP_PATHS: Array[String] = [
	"res://parts/resources/powder_barrel.tres",
	"res://parts/resources/rune_crystal.tres",
	"res://parts/resources/pitch_cauldron.tres",
	"res://parts/resources/wood_shield.tres"
]

const HOUSE_DROP_PATHS: Array[String] = [
	"res://parts/resources/wood_palisade.tres",
	"res://parts/resources/wood_shield.tres",
	"res://parts/resources/castle_merlon.tres",
	"res://parts/resources/pitch_cauldron.tres"
]

const BARN_DROP_PATHS: Array[String] = [
	"res://parts/resources/wood_palisade.tres",
	"res://parts/resources/wood_shield.tres",
	"res://parts/resources/catapult.tres",
	"res://parts/resources/iron_ram.tres",
	"res://parts/resources/millstone.tres"
]

const FENCE_DROP_PATHS: Array[String] = [
	"res://parts/resources/wood_palisade.tres",
	"res://parts/resources/wood_palisade.tres",
	"res://parts/resources/spear_barricade.tres",
	"res://parts/resources/wood_shield.tres"
]

const BARRICADE_DROP_PATHS: Array[String] = [
	"res://parts/resources/spear_barricade.tres",
	"res://parts/resources/spear_barricade.tres",
	"res://parts/resources/wood_shield.tres",
	"res://parts/resources/iron_ram.tres",
	"res://parts/resources/wood_palisade.tres"
]

const CART_DROP_PATHS: Array[String] = [
	"res://parts/resources/wood_palisade.tres",
	"res://parts/resources/powder_barrel.tres",
	"res://parts/resources/catapult.tres",
	"res://parts/resources/wood_shield.tres"
]

const WELL_DROP_PATHS: Array[String] = [
	"res://parts/resources/castle_merlon.tres",
	"res://parts/resources/millstone.tres",
	"res://parts/resources/rune_crystal.tres",
	"res://parts/resources/pitch_cauldron.tres"
]

const CAMP_DROP_PATHS: Array[String] = [
	"res://parts/resources/wood_shield.tres",
	"res://parts/resources/spear_barricade.tres",
	"res://parts/resources/powder_barrel.tres",
	"res://parts/resources/pitch_cauldron.tres",
	"res://parts/resources/ballista.tres"
]

const DAMAGE_STAGE_60_RATIO: float = 0.60
const DAMAGE_STAGE_30_RATIO: float = 0.30
const STAGE_1_SINK_Y: float = -0.08
const STAGE_2_SINK_Y: float = -0.18
const STAGE_1_TILT_DEG: float = 5.0
const STAGE_2_TILT_DEG: float = 11.0
const DOMINO_COLLAPSE_RADIUS: float = 7.5
const DOMINO_CAMP_DAMAGE: float = 55.0
const DOMINO_ENEMY_DAMAGE: float = 42.0

@export var structure_type: StructureType = StructureType.TENT_CAMP
@export var max_hp: float = 48.0
@export var parts_to_drop: int = 3
@export var shards_to_drop: int = 3

@onready var visual_root: Node3D = $VisualRoot
@onready var collision_shape: CollisionShape3D = $CollisionShape3D

var _current_hp: float = 48.0
var _is_destroyed: bool = false
var _spin_hub: Node3D = null
var _is_stone_heavy: bool = false
var _damage_stage: int = 0
var _stage_60_triggered: bool = false
var _stage_30_triggered: bool = false
var _tilt_dir: Vector2 = Vector2(0.8, 0.6)
var _structure_height: float = 2.0
var _mesh_entries: Array[Dictionary] = []
var _shudder_tween: Tween = null
var _flash_gen: int = 0
var _critical_smoke: CPUParticles3D = null
var _critical_embers: CPUParticles3D = null
var _chimney_smoke: CPUParticles3D = null


func configure_structure(stype: StructureType) -> void:
	structure_type = stype
	if is_inside_tree():
		_apply_structure_setup()


func _ready() -> void:
	add_to_group("destructible_camps")
	_apply_structure_setup()


func _apply_structure_setup() -> void:
	for child: Node in visual_root.get_children():
		child.queue_free()
	_spin_hub = null
	_is_stone_heavy = false
	_damage_stage = 0
	_stage_60_triggered = false
	_stage_30_triggered = false
	_flash_gen = 0
	_critical_smoke = null
	_critical_embers = null
	_chimney_smoke = null
	_mesh_entries.clear()
	if _shudder_tween != null and is_instance_valid(_shudder_tween):
		_shudder_tween.kill()
	_shudder_tween = null

	visual_root.position = Vector3.ZERO
	visual_root.rotation = Vector3.ZERO
	visual_root.scale = Vector3.ONE

	var raw_dir: Vector2 = Vector2(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0))
	if raw_dir.length_squared() < 0.01:
		raw_dir = Vector2(0.8, 0.6)
	_tilt_dir = raw_dir.normalized()

	var box_size: Vector3 = Vector3(2.4, 2.0, 2.4)
	match structure_type:
		StructureType.HALF_TIMBER_HOUSE:
			max_hp = 78.0
			parts_to_drop = 4
			shards_to_drop = 4
			box_size = Vector3(3.1, 2.8, 2.7)
			VisualBuilder.build_half_timber_house(visual_root, randf() > 0.5, 1.0)
		StructureType.BARN:
			max_hp = 70.0
			parts_to_drop = 4
			shards_to_drop = 3
			box_size = Vector3(3.8, 2.8, 3.0)
			VisualBuilder.build_barn(visual_root)
		StructureType.WINDMILL:
			max_hp = 90.0
			parts_to_drop = 4
			shards_to_drop = 5
			box_size = Vector3(2.8, 4.0, 2.8)
			_is_stone_heavy = true
			_spin_hub = VisualBuilder.build_windmill(visual_root)
		StructureType.MARKET_STALL:
			max_hp = 38.0
			parts_to_drop = 2
			shards_to_drop = 3
			box_size = Vector3(2.4, 2.0, 1.5)
			VisualBuilder.build_market_stall(visual_root)
		StructureType.WOOD_FENCE:
			max_hp = 20.0
			parts_to_drop = 1
			shards_to_drop = 1
			box_size = Vector3(2.2, 1.2, 0.65)
			VisualBuilder.build_wood_fence(visual_root)
		StructureType.WATCHTOWER:
			max_hp = 105.0
			parts_to_drop = 4
			shards_to_drop = 5
			box_size = Vector3(2.4, 3.8, 2.4)
			_is_stone_heavy = true
			VisualBuilder.build_watchtower(visual_root)
		StructureType.BARRICADE:
			max_hp = 34.0
			parts_to_drop = 2
			shards_to_drop = 2
			box_size = Vector3(2.3, 1.4, 1.2)
			VisualBuilder.build_barricade(visual_root)
		StructureType.CART:
			max_hp = 32.0
			parts_to_drop = 2
			shards_to_drop = 2
			box_size = Vector3(1.6, 1.4, 2.0)
			VisualBuilder.build_wooden_cart(visual_root)
		StructureType.STONE_WELL:
			max_hp = 85.0
			parts_to_drop = 3
			shards_to_drop = 4
			box_size = Vector3(2.1, 2.2, 2.1)
			_is_stone_heavy = true
			VisualBuilder.build_stone_well(visual_root)
		_:
			max_hp = 48.0
			parts_to_drop = 3
			shards_to_drop = 3
			box_size = Vector3(2.4, 2.0, 2.4)
			VisualBuilder.build_camp_visual(visual_root)

	_structure_height = box_size.y
	_current_hp = max_hp
	_collect_mesh_entries(visual_root)
	if structure_type == StructureType.HALF_TIMBER_HOUSE or structure_type == StructureType.BARN or structure_type == StructureType.WINDMILL:
		_attach_chimney_smoke()
	if collision_shape != null:
		var box: BoxShape3D = BoxShape3D.new()
		box.size = box_size
		collision_shape.shape = box
		collision_shape.position = Vector3(0.0, box_size.y * 0.5, 0.0)


func _process(delta: float) -> void:
	if _spin_hub != null and is_instance_valid(_spin_hub):
		var speed_mult: float = 1.0 if _damage_stage == 0 else (0.65 if _damage_stage == 1 else 0.30)
		_spin_hub.rotate_z(delta * 1.45 * speed_mult)


func take_damage(amount: float) -> void:
	if _is_destroyed:
		return
	_current_hp -= amount
	if amount >= 1.0:
		EventBus.spawn_damage_number.emit(global_position + Vector3(0.0, 0.8, 0.0), amount, Color(0.95, 0.84, 0.65, 1.0), amount >= 45.0)

	if _current_hp <= 0.0:
		_destroy_camp()
		return

	var stage_changed: bool = _evaluate_damage_stages()
	_flash_meshes(0.08)
	_play_hit_shudder(stage_changed)


func _evaluate_damage_stages() -> bool:
	var hp_ratio: float = clampf(_current_hp / maxf(max_hp, 0.001), 0.0, 1.0)
	if not _stage_30_triggered and hp_ratio <= DAMAGE_STAGE_30_RATIO:
		_stage_60_triggered = true
		_stage_30_triggered = true
		_damage_stage = 2
		_apply_critical_darkening()
		_spawn_damage_stage_fx(true)
		_attach_critical_smoke_fx()
		return true
	if not _stage_60_triggered and hp_ratio <= DAMAGE_STAGE_60_RATIO:
		_stage_60_triggered = true
		_damage_stage = 1
		_spawn_damage_stage_fx(false)
		return true
	return false


func _get_stage_base_position() -> Vector3:
	if _damage_stage >= 2:
		return Vector3(0.0, STAGE_2_SINK_Y, 0.0)
	if _damage_stage == 1:
		return Vector3(0.0, STAGE_1_SINK_Y, 0.0)
	return Vector3.ZERO


func _get_stage_base_rotation() -> Vector3:
	if _damage_stage >= 2:
		var tilt_rad: float = deg_to_rad(STAGE_2_TILT_DEG)
		return Vector3(_tilt_dir.x * tilt_rad, deg_to_rad(6.0), _tilt_dir.y * tilt_rad)
	if _damage_stage == 1:
		var tilt_rad: float = deg_to_rad(STAGE_1_TILT_DEG)
		return Vector3(_tilt_dir.x * tilt_rad, deg_to_rad(2.5), _tilt_dir.y * tilt_rad)
	return Vector3.ZERO


func _play_hit_shudder(is_stage_transition: bool) -> void:
	if not is_instance_valid(visual_root):
		return
	if _shudder_tween != null and is_instance_valid(_shudder_tween):
		_shudder_tween.kill()

	var base_pos: Vector3 = _get_stage_base_position()
	var base_rot: Vector3 = _get_stage_base_rotation()
	var jitter: float = 0.12 if is_stage_transition else 0.06
	var rot_jitter: float = 0.07 if is_stage_transition else 0.035
	var shudder_pos: Vector3 = base_pos + Vector3(randf_range(-jitter, jitter), -0.03, randf_range(-jitter, jitter))
	var shudder_rot: Vector3 = base_rot + Vector3(randf_range(-rot_jitter, rot_jitter), randf_range(-rot_jitter, rot_jitter), randf_range(-rot_jitter, rot_jitter))
	var squash_scale: Vector3 = Vector3(1.14, 0.86, 1.14) if is_stage_transition else Vector3(1.10, 0.90, 1.10)
	var settle_time: float = 0.15 if is_stage_transition else 0.10

	_shudder_tween = create_tween()
	_shudder_tween.set_parallel(true)
	_shudder_tween.tween_property(visual_root, "position", shudder_pos, 0.05)
	_shudder_tween.tween_property(visual_root, "rotation", shudder_rot, 0.05)
	_shudder_tween.tween_property(visual_root, "scale", squash_scale, 0.05)
	_shudder_tween.chain().set_parallel(true)
	_shudder_tween.tween_property(visual_root, "position", base_pos, settle_time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_shudder_tween.tween_property(visual_root, "rotation", base_rot, settle_time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	_shudder_tween.tween_property(visual_root, "scale", Vector3.ONE, settle_time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)


func _collect_mesh_entries(node: Node) -> void:
	if node.is_queued_for_deletion():
		return
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		_mesh_entries.append({
			"mesh": mi,
			"base": mi.material_override,
			"dark": null
		})
	for child: Node in node.get_children():
		_collect_mesh_entries(child)


func _apply_critical_darkening() -> void:
	for entry: Dictionary in _mesh_entries:
		var raw_mesh: Variant = entry.get("mesh", null)
		if not is_instance_valid(raw_mesh):
			continue
		var mi: MeshInstance3D = raw_mesh as MeshInstance3D
		if mi == null:
			continue
		var raw_base: Variant = entry.get("base", null)
		if not is_instance_valid(raw_base):
			continue
		var base_mat: Material = raw_base as Material
		if base_mat is StandardMaterial3D:
			var base_std: StandardMaterial3D = base_mat as StandardMaterial3D
			if base_std.emission_enabled:
				continue
			var dup_mat: Resource = base_std.duplicate()
			if is_instance_valid(dup_mat):
				var dark_std: StandardMaterial3D = dup_mat as StandardMaterial3D
				if dark_std != null:
					dark_std.albedo_color = base_std.albedo_color.darkened(0.45)
					dark_std.roughness = minf(base_std.roughness + 0.16, 1.0)
					entry["dark"] = dark_std
					mi.material_override = dark_std


func _flash_meshes(duration: float) -> void:
	if not is_inside_tree() or _mesh_entries.is_empty():
		return
	_flash_gen += 1
	var active_gen: int = _flash_gen
	var flash_mat: StandardMaterial3D = VisualBuilder.get_flash_material()
	for entry: Dictionary in _mesh_entries:
		var raw_mesh: Variant = entry.get("mesh", null)
		if not is_instance_valid(raw_mesh):
			continue
		var mi: MeshInstance3D = raw_mesh as MeshInstance3D
		if mi != null:
			mi.material_override = flash_mat

	var timer: SceneTreeTimer = get_tree().create_timer(duration)
	timer.timeout.connect(func() -> void:
		if not is_instance_valid(self) or _is_destroyed or _flash_gen != active_gen:
			return
		for entry: Dictionary in _mesh_entries:
			var raw_mesh: Variant = entry.get("mesh", null)
			if not is_instance_valid(raw_mesh):
				continue
			var mi: MeshInstance3D = raw_mesh as MeshInstance3D
			if mi == null:
				continue
			var restore_raw: Variant = entry.get("dark", null) if _damage_stage >= 2 else entry.get("base", null)
			if restore_raw == null or not is_instance_valid(restore_raw):
				restore_raw = entry.get("base", null)
			if is_instance_valid(restore_raw):
				mi.material_override = restore_raw as Material
			else:
				mi.material_override = null
	)


func _spawn_damage_stage_fx(is_critical: bool) -> void:
	if not is_inside_tree():
		return
	var fx_parent: Node = get_tree().current_scene
	if not is_instance_valid(fx_parent):
		return
	var fx_pos: Vector3 = global_position + Vector3(0.0, _structure_height * 0.45, 0.0)
	var debris_mat: MedievalMaterials.MatType = MedievalMaterials.MatType.WEATHERED_STONE if _is_stone_heavy else MedievalMaterials.MatType.LIGHT_TIMBER
	var chunk_count: int = 12 if is_critical else 7
	var chunk_speed: float = 7.2 if is_critical else 5.4
	VisualBuilder.spawn_debris_chunks(fx_parent, fx_pos, debris_mat, chunk_count, chunk_speed)
	_spawn_dust_puff(fx_parent, fx_pos, 22 if is_critical else 14, 1.35 if is_critical else 1.0)
	if is_critical:
		VisualBuilder.spawn_burst_particles(fx_parent, fx_pos, Color(1.0, 0.42, 0.12, 1.0), 10, 5.5, 0.18)


func _spawn_dust_puff(fx_parent: Node, world_pos: Vector3, amount: int, scale_mult: float) -> void:
	if not is_instance_valid(fx_parent):
		return
	var particles: CPUParticles3D = CPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = 0.65
	particles.one_shot = true
	particles.explosiveness = 0.90
	particles.emitting = true
	particles.direction = Vector3(0.0, 1.0, 0.0)
	particles.spread = 82.0
	particles.initial_velocity_min = 2.2 * scale_mult
	particles.initial_velocity_max = 4.6 * scale_mult
	particles.gravity = Vector3(0.0, -3.2, 0.0)
	particles.damping_min = 2.0
	particles.damping_max = 3.8
	particles.scale_amount_min = 0.24 * scale_mult
	particles.scale_amount_max = 0.52 * scale_mult

	var puff_mesh: SphereMesh = SphereMesh.new()
	puff_mesh.radius = 0.5
	puff_mesh.height = 1.0
	puff_mesh.radial_segments = 6
	puff_mesh.rings = 4
	var dust_color: Color = Color(0.56, 0.53, 0.48, 0.72) if _is_stone_heavy else Color(0.62, 0.55, 0.44, 0.72)
	var puff_mat: StandardMaterial3D = StandardMaterial3D.new()
	puff_mat.albedo_color = dust_color
	puff_mat.roughness = 1.0
	puff_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	puff_mesh.material = puff_mat
	particles.mesh = puff_mesh

	var cleanup_timer: Timer = Timer.new()
	cleanup_timer.wait_time = 1.2
	cleanup_timer.one_shot = true
	cleanup_timer.autostart = true
	cleanup_timer.timeout.connect(particles.queue_free)
	particles.add_child(cleanup_timer)

	fx_parent.add_child(particles)
	particles.global_position = world_pos
	particles.finished.connect(particles.queue_free)


func _attach_critical_smoke_fx() -> void:
	if not is_instance_valid(visual_root):
		return
	var mount_pos: Vector3 = Vector3(0.0, _structure_height * 0.55, 0.0)

	if _critical_smoke == null or not is_instance_valid(_critical_smoke):
		var smoke: CPUParticles3D = CPUParticles3D.new()
		smoke.name = "CriticalSmokeFX"
		smoke.amount = 10
		smoke.lifetime = 1.15
		smoke.one_shot = false
		smoke.emitting = true
		smoke.direction = Vector3(0.0, 1.0, 0.0)
		smoke.spread = 22.0
		smoke.initial_velocity_min = 1.1
		smoke.initial_velocity_max = 2.1
		smoke.gravity = Vector3(0.0, 0.65, 0.0)
		smoke.scale_amount_min = 0.28
		smoke.scale_amount_max = 0.60
		var smoke_mesh: SphereMesh = SphereMesh.new()
		smoke_mesh.radius = 0.45
		smoke_mesh.height = 0.9
		smoke_mesh.radial_segments = 6
		smoke_mesh.rings = 4
		var smoke_mat: StandardMaterial3D = StandardMaterial3D.new()
		smoke_mat.albedo_color = Color(0.16, 0.14, 0.13, 0.68)
		smoke_mat.roughness = 1.0
		smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smoke_mesh.material = smoke_mat
		smoke.mesh = smoke_mesh
		visual_root.add_child(smoke)
		smoke.position = mount_pos
		_critical_smoke = smoke

	if _critical_embers == null or not is_instance_valid(_critical_embers):
		var embers: CPUParticles3D = CPUParticles3D.new()
		embers.name = "CriticalEmbersFX"
		embers.amount = 6
		embers.lifetime = 0.75
		embers.one_shot = false
		embers.emitting = true
		embers.direction = Vector3(0.0, 1.0, 0.0)
		embers.spread = 35.0
		embers.initial_velocity_min = 1.8
		embers.initial_velocity_max = 3.2
		embers.gravity = Vector3(0.0, 0.4, 0.0)
		embers.scale_amount_min = 0.06
		embers.scale_amount_max = 0.12
		var ember_mesh: BoxMesh = BoxMesh.new()
		ember_mesh.size = Vector3(1.0, 1.0, 1.0)
		ember_mesh.material = VisualBuilder.make_material(Color(1.0, 0.42, 0.08, 1.0), 2.2, 0.0, 0.5)
		embers.mesh = ember_mesh
		visual_root.add_child(embers)
		embers.position = mount_pos
		_critical_embers = embers


func _attach_chimney_smoke() -> void:
	if not is_instance_valid(visual_root):
		return
	var smoke: CPUParticles3D = CPUParticles3D.new()
	smoke.name = "ChimneySmokeFX"
	smoke.amount = 4
	smoke.lifetime = 2.0
	smoke.emitting = true
	smoke.direction = Vector3(0.18, 1.0, 0.10)
	smoke.spread = 14.0
	smoke.initial_velocity_min = 0.7
	smoke.initial_velocity_max = 1.25
	smoke.gravity = Vector3(0.0, 0.35, 0.0)
	smoke.scale_amount_min = 0.22
	smoke.scale_amount_max = 0.42
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var puff_mesh: SphereMesh = SphereMesh.new()
	puff_mesh.radius = 0.42
	puff_mesh.height = 0.84
	puff_mesh.radial_segments = 5
	puff_mesh.rings = 3
	var mat: StandardMaterial3D = VisualBuilder.make_material(Color(0.76, 0.75, 0.72, 0.36), 0.0, 0.0, 1.0, 0.36)
	puff_mesh.material = mat
	smoke.mesh = puff_mesh
	smoke.position = Vector3(0.45, _structure_height + 0.15, -0.25)
	visual_root.add_child(smoke)
	_chimney_smoke = smoke


func _destroy_camp(domino_depth: int = 0) -> void:
	if _is_destroyed:
		return
	_is_destroyed = true

	var pos: Vector3 = global_position + Vector3(0.0, 0.85, 0.0)
	var fx_parent: Node = get_tree().current_scene
	VisualBuilder.spawn_debris_chunks(fx_parent, pos, MedievalMaterials.MatType.LIGHT_TIMBER, 16, 9.0)
	if _is_stone_heavy:
		VisualBuilder.spawn_debris_chunks(fx_parent, pos, MedievalMaterials.MatType.WEATHERED_STONE, 14, 7.5)
	else:
		VisualBuilder.spawn_burst_particles(fx_parent, pos, VisualBuilder.COL_CRIMSON, 10, 7.0, 0.22)

	if is_instance_valid(fx_parent):
		var rubble: Node3D = Node3D.new()
		rubble.name = "RubbleMound"
		fx_parent.add_child(rubble)
		rubble.global_position = Vector3(global_position.x, MedievalLevelBuilder.get_ground_y(get_tree(), global_position.x, global_position.z), global_position.z)
		VisualBuilder.build_rubble_mound(rubble, _is_stone_heavy)

	EventBus.request_hit_stop.emit(0.04)
	EventBus.request_screen_shake.emit(0.38, 0.22)

	if domino_depth < 2:
		_trigger_domino_collapse(fx_parent, domino_depth + 1)

	var drop_pool: Array[String] = _get_themed_drop_pool()
	for i: int in range(parts_to_drop):
		var chosen_path: String = _pick_drop_path(i, drop_pool)
		var loaded_res: Resource = load(chosen_path)
		if is_instance_valid(loaded_res):
			var part_res: PartData = loaded_res as PartData
			if part_res != null:
				var angle: float = (float(i) / float(maxi(parts_to_drop, 1))) * TAU + randf_range(-0.35, 0.35)
				var launch: Vector3 = Vector3(cos(angle), 0.0, sin(angle)) * randf_range(4.0, 6.5)
				EventBus.spawn_loose_part.emit(part_res, pos, launch)

	for i: int in range(shards_to_drop):
		EventBus.spawn_rune_shard.emit(pos + Vector3(randf_range(-0.9, 0.9), 0.0, randf_range(-0.9, 0.9)), 10)

	EventBus.camp_destroyed.emit(global_position)
	queue_free()


func _trigger_domino_collapse(fx_parent: Node, next_depth: int) -> void:
	VisualBuilder.spawn_shockwave_ring(fx_parent, global_position, DOMINO_COLLAPSE_RADIUS, Color(0.95, 0.62, 0.28, 1.0), 0.35)
	var rad_sq: float = DOMINO_COLLAPSE_RADIUS * DOMINO_COLLAPSE_RADIUS
	for node: Node in get_tree().get_nodes_in_group("destructible_camps"):
		if node == self or not is_instance_valid(node):
			continue
		if node is DestructibleCamp:
			var other_camp: DestructibleCamp = node as DestructibleCamp
			if other_camp._is_destroyed:
				continue
			var dsq: float = other_camp.global_position.distance_squared_to(global_position)
			if dsq <= rad_sq:
				if other_camp._current_hp <= DOMINO_CAMP_DAMAGE:
					other_camp._destroy_camp(next_depth)
				else:
					other_camp.take_damage(DOMINO_CAMP_DAMAGE)
	for en: Node in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(en):
			continue
		var enemy_node: Node3D = en as Node3D
		if enemy_node != null and enemy_node.global_position.distance_squared_to(global_position) <= rad_sq and enemy_node.has_method("take_damage"):
			var kb_dir: Vector3 = Vector3(enemy_node.global_position.x - global_position.x, 0.0, enemy_node.global_position.z - global_position.z)
			kb_dir = kb_dir.normalized() if kb_dir.length_squared() > 0.01 else Vector3.FORWARD
			enemy_node.call("take_damage", DOMINO_ENEMY_DAMAGE, kb_dir * 12.0, false)


func _pick_drop_path(drop_index: int, drop_pool: Array[String]) -> String:
	if drop_index == 0:
		match structure_type:
			StructureType.WINDMILL:
				return "res://parts/resources/windmill_blade.tres"
			StructureType.WATCHTOWER:
				return "res://parts/resources/ballista.tres"
			StructureType.MARKET_STALL:
				return "res://parts/resources/powder_barrel.tres"
			StructureType.BARRICADE:
				return "res://parts/resources/spear_barricade.tres"
			StructureType.STONE_WELL:
				return "res://parts/resources/millstone.tres"
	if drop_index == 1 and structure_type == StructureType.WINDMILL:
		return "res://parts/resources/millstone.tres"
	if drop_pool.is_empty():
		return PART_DROP_PATHS[randi() % PART_DROP_PATHS.size()]
	return drop_pool[randi() % drop_pool.size()]


func _get_themed_drop_pool() -> Array[String]:
	match structure_type:
		StructureType.WINDMILL:
			return WINDMILL_DROP_PATHS
		StructureType.WATCHTOWER:
			return WATCHTOWER_DROP_PATHS
		StructureType.MARKET_STALL:
			return MARKET_DROP_PATHS
		StructureType.HALF_TIMBER_HOUSE:
			return HOUSE_DROP_PATHS
		StructureType.BARN:
			return BARN_DROP_PATHS
		StructureType.WOOD_FENCE:
			return FENCE_DROP_PATHS
		StructureType.BARRICADE:
			return BARRICADE_DROP_PATHS
		StructureType.CART:
			return CART_DROP_PATHS
		StructureType.STONE_WELL:
			return WELL_DROP_PATHS
		StructureType.TENT_CAMP:
			return CAMP_DROP_PATHS
	return PART_DROP_PATHS
