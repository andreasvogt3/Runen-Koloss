class_name JuiceManager
extends Node

## Steuert Hit-Stop (mit Anti-Stutter-Cooldown) und weichen Trauma-/Richtungs-Screen-Shake fuer die Kamera.

const HIT_STOP_TIME_SCALE: float = 0.04
const HIT_STOP_MIN_DURATION: float = 0.015
const HIT_STOP_MAX_DURATION: float = 0.065
const HIT_STOP_COOLDOWN: float = 0.30
const HIT_STOP_COOLDOWN_MSEC: int = 300
const HIT_STOP_FAILSAFE_PAD_MSEC: int = 25

const MAX_SHAKE_OFFSET: float = 0.72
const MAX_KICK_OFFSET: float = 0.34
const TRAUMA_DECAY_MIN: float = 1.65
const TRAUMA_DECAY_MAX: float = 3.50
const SHAKE_FREQUENCY: float = 36.0
const KICK_DECAY_SPEED: float = 16.0
const DIRECTIONAL_KICK_SCALE: float = 0.42

var _camera: Camera3D = null
var _hit_stop_token: int = 0
var _hit_stop_active: bool = false
var _last_hit_stop_msec: int = -HIT_STOP_COOLDOWN_MSEC
var _hit_stop_end_msec: int = 0

var _trauma: float = 0.0
var _trauma_decay_rate: float = TRAUMA_DECAY_MIN
var _shake_phase: float = 0.0
var _kick_angle: float = 0.0
var _directional_kick: Vector2 = Vector2.ZERO


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.request_hit_stop.connect(_on_request_hit_stop)
	EventBus.request_screen_shake.connect(_on_request_screen_shake)


func register_camera(cam: Camera3D) -> void:
	_camera = cam
	_reset_camera_offsets()


func _on_request_hit_stop(duration: float) -> void:
	if not is_inside_tree():
		return
	var tree: SceneTree = get_tree()
	if tree == null or tree.paused:
		_cancel_hit_stop()
		return
	var now_msec: int = Time.get_ticks_msec()
	if _hit_stop_active or (now_msec - _last_hit_stop_msec) < HIT_STOP_COOLDOWN_MSEC:
		return

	var clamped_dur: float = clampf(duration, HIT_STOP_MIN_DURATION, HIT_STOP_MAX_DURATION)
	_last_hit_stop_msec = now_msec
	_hit_stop_active = true
	_hit_stop_token += 1
	var my_token: int = _hit_stop_token
	_hit_stop_end_msec = now_msec + int(roundf(clamped_dur * 1000.0)) + HIT_STOP_FAILSAFE_PAD_MSEC
	Engine.time_scale = HIT_STOP_TIME_SCALE

	var timer: SceneTreeTimer = tree.create_timer(clamped_dur, true, false, true)
	timer.timeout.connect(func() -> void:
		if not is_instance_valid(self) or not is_inside_tree():
			return
		if _hit_stop_token == my_token:
			_hit_stop_active = false
			Engine.time_scale = 1.0
	)


func _on_request_screen_shake(intensity: float, duration: float) -> void:
	if intensity <= 0.0:
		return
	var incoming_trauma: float = clampf(intensity, 0.0, 1.0)
	var req_decay: float = clampf(incoming_trauma / maxf(duration, 0.08), TRAUMA_DECAY_MIN, TRAUMA_DECAY_MAX)
	if _trauma <= 0.001:
		_trauma = incoming_trauma
		_trauma_decay_rate = req_decay
	else:
		_trauma = clampf(maxf(_trauma, incoming_trauma) + minf(_trauma, incoming_trauma) * 0.32, 0.0, 1.0)
		_trauma_decay_rate = lerpf(_trauma_decay_rate, minf(_trauma_decay_rate, req_decay), 0.5)

	_kick_angle = fmod(_kick_angle + randf_range(1.15, 2.35), TAU)
	var kick_dir: Vector2 = Vector2(cos(_kick_angle), sin(_kick_angle))
	var kick_impulse: float = incoming_trauma * DIRECTIONAL_KICK_SCALE
	_directional_kick = (_directional_kick + kick_dir * kick_impulse).limit_length(MAX_KICK_OFFSET)


func _process(delta: float) -> void:
	var tree: SceneTree = get_tree()
	if tree != null and tree.paused:
		_cancel_hit_stop()
		_reset_shake_state()
		return

	if _hit_stop_active and Time.get_ticks_msec() >= _hit_stop_end_msec:
		_cancel_hit_stop()

	if _camera == null or not is_instance_valid(_camera):
		return

	if _trauma > 0.0 or _directional_kick.length_squared() > 0.00001:
		var safe_scale: float = maxf(Engine.time_scale, 0.02)
		var step_delta: float = clampf(delta / safe_scale, 0.0, 0.05)

		_trauma = maxf(_trauma - _trauma_decay_rate * step_delta, 0.0)
		var shake_power: float = _trauma * _trauma
		_shake_phase += step_delta * SHAKE_FREQUENCY

		var osc_x: float = sin(_shake_phase) * 0.65 + cos(_shake_phase * 1.73 + 0.9) * 0.35
		var osc_y: float = cos(_shake_phase * 1.29 + 0.4) * 0.65 + sin(_shake_phase * 2.11 + 1.7) * 0.35
		var osc_offset: Vector2 = Vector2(osc_x, osc_y) * (shake_power * MAX_SHAKE_OFFSET)

		var kick_decay: float = exp(-KICK_DECAY_SPEED * step_delta)
		_directional_kick *= kick_decay

		var total_offset: Vector2 = (osc_offset + _directional_kick).limit_length(MAX_SHAKE_OFFSET)
		_camera.h_offset = total_offset.x
		_camera.v_offset = total_offset.y

		if _trauma <= 0.0 and _directional_kick.length_squared() <= 0.00001:
			_reset_shake_state()
	else:
		_reset_camera_offsets()


func _cancel_hit_stop() -> void:
	if _hit_stop_active or not is_equal_approx(Engine.time_scale, 1.0):
		_hit_stop_token += 1
		_hit_stop_active = false
		Engine.time_scale = 1.0


func _reset_shake_state() -> void:
	_trauma = 0.0
	_trauma_decay_rate = TRAUMA_DECAY_MIN
	_directional_kick = Vector2.ZERO
	_reset_camera_offsets()


func _reset_camera_offsets() -> void:
	if _camera != null and is_instance_valid(_camera):
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0


func _exit_tree() -> void:
	_cancel_hit_stop()
	Engine.time_scale = 1.0
	_reset_shake_state()
	if EventBus.request_hit_stop.is_connected(_on_request_hit_stop):
		EventBus.request_hit_stop.disconnect(_on_request_hit_stop)
	if EventBus.request_screen_shake.is_connected(_on_request_screen_shake):
		EventBus.request_screen_shake.disconnect(_on_request_screen_shake)
