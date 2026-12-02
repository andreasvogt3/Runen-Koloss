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

	_current_hp = max_hp
	if collision_shape != null:
		var box: BoxShape3D = BoxShape3D.new()
		box.size = box_size
		collision_shape.shape = box
		collision_shape.position = Vector3(0.0, box_size.y * 0.5, 0.0)


func _process(delta: float) -> void:
	if _spin_hub != null and is_instance_valid(_spin_hub):
		_spin_hub.rotate_z(delta * 1.45)


func take_damage(amount: float) -> void:
	if _is_destroyed:
		return
		_current_hp -= amount
	VisualBuilder.flash_node_meshes(visual_root, 0.08)
	if amount >= 1.0:
		EventBus.spawn_damage_number.emit(global_position + Vector3(0.0, 0.8, 0.0), amount, Color(0.95, 0.84, 0.65, 1.0), amount >= 45.0)

	var tween: Tween = create_tween()
	tween.tween_property(visual_root, "scale", Vector3(1.10, 0.90, 1.10), 0.06)
	tween.tween_property(visual_root, "scale", Vector3.ONE, 0.10)

	if _current_hp <= 0.0:
		_destroy_camp()


func _destroy_camp() -> void:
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

	EventBus.request_hit_stop.emit(0.04)
	EventBus.request_screen_shake.emit(0.38, 0.22)

	var drop_pool: Array[String] = _get_themed_drop_pool()
	for i: int in range(parts_to_drop):
		var chosen_path: String = drop_pool[randi() % drop_pool.size()]
		var part_res: PartData = load(chosen_path) as PartData
		if part_res != null:
			var angle: float = (float(i) / float(maxi(parts_to_drop, 1))) * TAU + randf_range(-0.35, 0.35)
			var launch: Vector3 = Vector3(cos(angle), 0.0, sin(angle)) * randf_range(4.0, 6.5)
			EventBus.spawn_loose_part.emit(part_res, pos, launch)

	for i: int in range(shards_to_drop):
		EventBus.spawn_rune_shard.emit(pos + Vector3(randf_range(-0.9, 0.9), 0.0, randf_range(-0.9, 0.9)), 10)

	EventBus.camp_destroyed.emit(global_position)
	queue_free()


func _get_themed_drop_pool() -> Array[String]:
	if structure_type == StructureType.STONE_WELL or structure_type == StructureType.WATCHTOWER:
		return STONE_DROP_PATHS
	if structure_type == StructureType.WOOD_FENCE or structure_type == StructureType.CART:
		return WOOD_DROP_PATHS
	return PART_DROP_PATHS
