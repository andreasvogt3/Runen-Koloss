class_name DestructibleCamp
extends StaticBody3D

## Zerstoerbares mittelalterliches Zeltlager mit Kisten. Droppt beim Zerstoeren Bauteile & Runen-Splitter.

const PART_DROP_PATHS: Array[String] = [
	"res://parts/resources/wood_palisade.tres",
	"res://parts/resources/wood_shield.tres",
	"res://parts/resources/castle_merlon.tres",
	"res://parts/resources/millstone.tres",
	"res://parts/resources/ballista.tres",
	"res://parts/resources/catapult.tres",
	"res://parts/resources/spear_barricade.tres",
	"res://parts/resources/pitch_cauldron.tres"
]

@export var max_hp: float = 45.0
@export var parts_to_drop: int = 3
@export var shards_to_drop: int = 3

@onready var visual_root: Node3D = $VisualRoot

var _current_hp: float = 45.0
var _is_destroyed: bool = false


func _ready() -> void:
	add_to_group("destructible_camps")
	_current_hp = max_hp
	VisualBuilder.build_camp_visual(visual_root)


func take_damage(amount: float) -> void:
	if _is_destroyed:
		return
	_current_hp -= amount
	VisualBuilder.flash_node_meshes(visual_root, 0.08)

	var tween: Tween = create_tween()
	tween.tween_property(visual_root, "scale", Vector3(1.12, 0.88, 1.12), 0.06)
	tween.tween_property(visual_root, "scale", Vector3.ONE, 0.1)

	if _current_hp <= 0.0:
		_destroy_camp()


func _destroy_camp() -> void:
	if _is_destroyed:
		return
	_is_destroyed = true

	var pos: Vector3 = global_position + Vector3(0.0, 0.6, 0.0)
	var fx_parent: Node = get_tree().current_scene
	VisualBuilder.spawn_burst_particles(fx_parent, pos, VisualBuilder.COL_OAK, 20, 8.5, 0.25)
	VisualBuilder.spawn_burst_particles(fx_parent, pos, VisualBuilder.COL_CRIMSON, 12, 7.0, 0.22)
	EventBus.request_hit_stop.emit(0.04)
	EventBus.request_screen_shake.emit(0.35, 0.2)

	for i: int in range(parts_to_drop):
		var chosen_path: String = PART_DROP_PATHS[randi() % PART_DROP_PATHS.size()]
		var part_res: PartData = load(chosen_path) as PartData
		if part_res != null:
			var angle: float = (float(i) / float(parts_to_drop)) * TAU + randf_range(-0.4, 0.4)
			var launch: Vector3 = Vector3(cos(angle), 0.0, sin(angle)) * randf_range(4.0, 6.5)
			EventBus.spawn_loose_part.emit(part_res, pos, launch)

	for i: int in range(shards_to_drop):
		EventBus.spawn_rune_shard.emit(pos + Vector3(randf_range(-0.8, 0.8), 0.0, randf_range(-0.8, 0.8)), 10)

	EventBus.camp_destroyed.emit(global_position)
	queue_free()
