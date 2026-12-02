class_name JuiceManager
extends Node

## Steuert Hit-Stop (0.04s Einfrieren bei schweren Treffern) und Screen-Shake fuer die Kamera.

const HIT_STOP_TIME_SCALE: float = 0.03
const MAX_SHAKE_OFFSET: float = 0.85

var _camera: Camera3D = null
var _hit_stop_token: int = 0
var _shake_intensity: float = 0.0
var _shake_duration: float = 0.0
var _shake_timer: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	EventBus.request_hit_stop.connect(_on_request_hit_stop)
	EventBus.request_screen_shake.connect(_on_request_screen_shake)


func register_camera(cam: Camera3D) -> void:
	_camera = cam


func _on_request_hit_stop(duration: float) -> void:
	if get_tree().paused:
		return
	var clamped_dur: float = clampf(duration, 0.015, 0.12)
	_hit_stop_token += 1
	var my_token: int = _hit_stop_token
	Engine.time_scale = HIT_STOP_TIME_SCALE

	var timer: SceneTreeTimer = get_tree().create_timer(clamped_dur, true, false, true)
	timer.timeout.connect(func() -> void:
		if not is_instance_valid(self) or not is_inside_tree():
			return
		if _hit_stop_token == my_token:
			Engine.time_scale = 1.0
	)


func _on_request_screen_shake(intensity: float, duration: float) -> void:
	_shake_intensity = maxf(_shake_intensity, intensity)
	_shake_duration = maxf(_shake_duration, duration)
	_shake_timer = maxf(_shake_timer, duration)


func _process(delta: float) -> void:
	if _camera == null or not is_instance_valid(_camera):
		return
	if _shake_timer > 0.0 and _shake_duration > 0.0:
		_shake_timer = maxf(_shake_timer - delta, 0.0)
		var falloff: float = _shake_timer / _shake_duration
		var amp: float = minf(_shake_intensity * falloff, MAX_SHAKE_OFFSET)
		_camera.h_offset = randf_range(-amp, amp)
		_camera.v_offset = randf_range(-amp, amp)
		if _shake_timer <= 0.0:
			_shake_intensity = 0.0
			_shake_duration = 0.0
			_camera.h_offset = 0.0
			_camera.v_offset = 0.0
	else:
		_camera.h_offset = 0.0
		_camera.v_offset = 0.0


func _exit_tree() -> void:
	_hit_stop_token += 1
	Engine.time_scale = 1.0
	if EventBus.request_hit_stop.is_connected(_on_request_hit_stop):
		EventBus.request_hit_stop.disconnect(_on_request_hit_stop)
	if EventBus.request_screen_shake.is_connected(_on_request_screen_shake):
		EventBus.request_screen_shake.disconnect(_on_request_screen_shake)
