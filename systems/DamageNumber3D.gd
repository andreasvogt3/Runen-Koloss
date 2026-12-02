class_name DamageNumber3D
extends Node3D

## Schwebende 3D-Schadenszahl mit Anti-Overlap-Staffelung, Pop-In-Overshoot und Tier-Styling.

enum DamageTier {
	NORMAL,
	BLOCKED,
	FIRE,
	CRIT,
	SYNERGY,
}

const RECENT_WINDOW_MS: int = 420
const MAX_RECENT_TRACKED: int = 24
const OVERLAP_RADIUS_SQ: float = 2.75
const STAGGER_LANES: int = 8
const GOLDEN_ANGLE_RAD: float = 2.39996323
const BASE_Y_OFFSET: float = 1.45

static var _recent_popups: Array[Dictionary] = []
static var _lane_cursor: int = 0

var _label: Label3D = null
var _spawn_pos: Vector3 = Vector3.ZERO
var _tier: DamageTier = DamageTier.NORMAL


func configure(world_pos: Vector3, amount: float, color: Color, is_crit: bool) -> void:
	_tier = _classify_tier(amount, color, is_crit)
	_spawn_pos = _compute_staggered_position(world_pos)

	if _label != null and is_instance_valid(_label):
		_label.queue_free()

	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.no_depth_test = true
	_label.text = _format_damage_text(amount, _tier)
	_apply_tier_style(_label, _tier, amount, color)
	add_child(_label)


func _ready() -> void:
	global_position = _spawn_pos
	if _label == null or not is_instance_valid(_label):
		queue_free()
		return

	var peak_scale: Vector3 = _get_peak_scale(_tier)
	var settle_scale: Vector3 = _get_settle_scale(_tier)
	var rise_height: float = _get_rise_height(_tier)
	var lifetime: float = _get_lifetime(_tier)
	var fade_delay: float = lifetime * 0.42
	var fade_duration: float = lifetime - fade_delay

	_label.scale = Vector3(0.45, 0.45, 0.45)

	var motion_tween: Tween = create_tween()
	motion_tween.set_parallel(true)
	motion_tween.tween_property(self, "global_position:y", global_position.y + rise_height, lifetime).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	motion_tween.tween_property(_label, "modulate:a", 0.0, fade_duration).set_delay(fade_delay).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	motion_tween.tween_property(_label, "outline_modulate:a", 0.0, fade_duration).set_delay(fade_delay).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	motion_tween.chain().tween_callback(queue_free)

	var scale_tween: Tween = create_tween()
	scale_tween.tween_property(_label, "scale", peak_scale, 0.08).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	scale_tween.tween_property(_label, "scale", settle_scale, 0.14).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_BACK)


func _compute_staggered_position(world_pos: Vector3) -> Vector3:
	var now_ms: int = Time.get_ticks_msec()
	_prune_recent_popups(now_ms)

	var nearby_count: int = 0
	for entry: Dictionary in _recent_popups:
		var origin_val: Variant = entry.get("origin", Vector3.ZERO)
		if origin_val is Vector3:
			var origin_vec: Vector3 = origin_val
			if origin_vec.distance_squared_to(world_pos) <= OVERLAP_RADIUS_SQ:
				nearby_count += 1

	var lane: int = (_lane_cursor + nearby_count) % STAGGER_LANES
	_lane_cursor = (_lane_cursor + 1) % STAGGER_LANES

	var angle: float = float(lane) * GOLDEN_ANGLE_RAD
	var radial: float = 0.18 if nearby_count == 0 else clampf(0.32 + float(nearby_count) * 0.22, 0.32, 1.35)
	var y_stagger: float = clampf(float(nearby_count) * 0.24, 0.0, 1.25)
	if _tier == DamageTier.CRIT or _tier == DamageTier.SYNERGY:
		y_stagger += 0.18

	var staggered: Vector3 = world_pos + Vector3(
		cos(angle) * radial,
		BASE_Y_OFFSET + y_stagger,
		sin(angle) * radial * 0.65
	)

	_recent_popups.append({
		"origin": world_pos,
		"time_ms": now_ms,
	})
	if _recent_popups.size() > MAX_RECENT_TRACKED:
		_recent_popups.pop_front()

	return staggered


static func _prune_recent_popups(now_ms: int) -> void:
	var kept: Array[Dictionary] = []
	for entry: Dictionary in _recent_popups:
		var ts_val: Variant = entry.get("time_ms", 0)
		var ts: int = int(ts_val) if ts_val is int else 0
		if now_ms - ts <= RECENT_WINDOW_MS and now_ms >= ts:
			kept.append(entry)
	_recent_popups = kept


func _classify_tier(amount: float, color: Color, is_crit: bool) -> DamageTier:
	var max_c: float = maxf(color.r, maxf(color.g, color.b))
	var min_c: float = minf(color.r, minf(color.g, color.b))
	var chroma: float = max_c - min_c

	if not is_crit:
		var is_cool_steel: bool = color.b > color.r + 0.06 and color.r < 0.78 and color.g < 0.82
		var is_muted_grey: bool = chroma < 0.14 and color.r < 0.80
		if is_cool_steel or is_muted_grey:
			return DamageTier.BLOCKED

	var is_cyan_synergy: bool = color.b >= 0.78 and color.g >= 0.65 and color.r <= 0.60
	if is_cyan_synergy or (is_crit and amount >= 85.0):
		return DamageTier.SYNERGY

	var is_fire_hue: bool = color.r >= 0.82 and color.g >= 0.22 and color.g <= 0.68 and color.b <= 0.35
	if is_fire_hue:
		return DamageTier.FIRE

	if is_crit:
		return DamageTier.CRIT

	return DamageTier.NORMAL


func _format_damage_text(amount: float, tier: DamageTier) -> String:
	var rounded: int = int(round(amount))
	if amount > 0.0 and rounded < 1:
		rounded = 1
	match tier:
		DamageTier.SYNERGY:
			return "%d!!" % rounded if amount >= 85.0 else "%d!" % rounded
		DamageTier.CRIT:
			return "%d!" % rounded
		DamageTier.FIRE:
			return "%d!" % rounded if amount >= 40.0 else "%d" % rounded
		_:
			return "%d" % rounded


func _apply_tier_style(label: Label3D, tier: DamageTier, amount: float, source_color: Color) -> void:
	match tier:
		DamageTier.BLOCKED:
			label.font_size = 34
			label.outline_size = 7
			label.modulate = Color(0.68, 0.74, 0.84, 0.94)
			label.outline_modulate = Color(0.08, 0.10, 0.14, 0.95)
		DamageTier.FIRE:
			label.font_size = 56 if amount >= 40.0 else 50
			label.outline_size = 10
			label.modulate = Color(1.0, 0.56, 0.16, 1.0)
			label.outline_modulate = Color(0.18, 0.04, 0.02, 1.0)
		DamageTier.CRIT:
			label.font_size = 64
			label.outline_size = 12
			label.modulate = Color(1.0, 0.85, 0.24, 1.0)
			label.outline_modulate = Color(0.12, 0.06, 0.02, 1.0)
		DamageTier.SYNERGY:
			var is_cyan: bool = source_color.b >= 0.78 and source_color.g >= 0.65 and source_color.r <= 0.60
			label.font_size = 72
			label.outline_size = 13
			if is_cyan:
				label.modulate = Color(0.46, 0.95, 1.0, 1.0)
				label.outline_modulate = Color(0.05, 0.14, 0.22, 1.0)
			else:
				label.modulate = Color(1.0, 0.93, 0.42, 1.0)
				label.outline_modulate = Color(0.16, 0.08, 0.01, 1.0)
		_:
			label.font_size = 48 if amount >= 25.0 else 44
			label.outline_size = 9
			var is_ivory_or_warm: bool = source_color.r >= 0.85 and source_color.g >= 0.72 and source_color.b >= 0.55
			label.modulate = Color(0.98, 0.95, 0.88, 1.0) if is_ivory_or_warm else source_color
			label.outline_modulate = Color(0.05, 0.05, 0.07, 1.0)


func _get_peak_scale(tier: DamageTier) -> Vector3:
	match tier:
		DamageTier.BLOCKED:
			return Vector3(1.08, 1.08, 1.08)
		DamageTier.FIRE:
			return Vector3(1.34, 1.34, 1.34)
		DamageTier.CRIT:
			return Vector3(1.48, 1.48, 1.48)
		DamageTier.SYNERGY:
			return Vector3(1.62, 1.62, 1.62)
		_:
			return Vector3(1.26, 1.26, 1.26)


func _get_settle_scale(tier: DamageTier) -> Vector3:
	match tier:
		DamageTier.BLOCKED:
			return Vector3(0.88, 0.88, 0.88)
		DamageTier.FIRE:
			return Vector3(1.04, 1.04, 1.04)
		DamageTier.CRIT:
			return Vector3(1.10, 1.10, 1.10)
		DamageTier.SYNERGY:
			return Vector3(1.18, 1.18, 1.18)
		_:
			return Vector3.ONE


func _get_rise_height(tier: DamageTier) -> float:
	match tier:
		DamageTier.BLOCKED:
			return 0.95
		DamageTier.FIRE:
			return 1.50
		DamageTier.CRIT:
			return 1.75
		DamageTier.SYNERGY:
			return 1.95
		_:
			return 1.40


func _get_lifetime(tier: DamageTier) -> float:
	match tier:
		DamageTier.BLOCKED:
			return 0.48
		DamageTier.CRIT:
			return 0.74
		DamageTier.SYNERGY:
			return 0.82
		_:
			return 0.64
