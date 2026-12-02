class_name DamageNumber3D
extends Node3D

## Schwebende 3D-Schadenszahl mit Krit-Hervorhebung bei Synergie-Treffern.

var _label: Label3D = null
var _spawn_pos: Vector3 = Vector3.ZERO


func configure(world_pos: Vector3, amount: float, color: Color, is_crit: bool) -> void:
	_spawn_pos = world_pos + Vector3(randf_range(-0.35, 0.35), 1.45, randf_range(-0.35, 0.35))
	_label = Label3D.new()
	_label.text = "%d!" % int(round(amount)) if is_crit else "%d" % int(round(amount))
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.font_size = 64 if is_crit else 44
	_label.outline_size = 10
	_label.modulate = Color(1.0, 0.85, 0.24, 1.0) if is_crit else color
	_label.outline_modulate = Color(0.05, 0.05, 0.07, 1.0)
	add_child(_label)


func _ready() -> void:
	global_position = _spawn_pos
	if _label == null:
		queue_free()
		return
	var start_scale: Vector3 = Vector3(1.45, 1.45, 1.45)
	_label.scale = start_scale
	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.tween_property(self, "global_position:y", global_position.y + 1.55, 0.68).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(_label, "scale", Vector3.ONE, 0.22).set_ease(Tween.EASE_OUT)
	tween.tween_property(_label, "modulate:a", 0.0, 0.45).set_delay(0.25)
	tween.chain().tween_callback(queue_free)
