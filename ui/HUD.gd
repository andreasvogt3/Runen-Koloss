class_name HUD
extends CanvasLayer

## Kampagnen-HUD mit responsivem Layout, Boss-Phasenmarkern, Mission-1-Onboarding,
## Upgrade-Hotkeys [1]/[2]/[3] sowie polierten Pause-, Sieg- und Game-Over-Overlays.

const MAIN_MENU_PATH: String = "res://ui/MainMenu.tscn"
const MINIMAP_SCRIPT_PATH: String = "res://ui/MinimapWidget.gd"
const MISSION_1_ONBOARDING_TEXT: String = "WASD: Rollen | RMB: Magnet | Leertaste Tippen: Salve+Dash | Halten: 360°-Nova | Erobere Festungen & Schreine!"

const UPGRADE_PATHS: Array[String] = [
	"res://systems/upgrades/upgrade_magnet.tres",
	"res://systems/upgrades/upgrade_core_hp.tres",
	"res://systems/upgrades/upgrade_agility.tres",
	"res://systems/upgrades/upgrade_shrapnel.tres",
	"res://systems/upgrades/upgrade_part_armor.tres",
	"res://systems/upgrades/upgrade_weapons.tres"
]

@onready var stats_panel: PanelContainer = $RootControl/TopLeftPanel
@onready var wave_panel: PanelContainer = $RootControl/TopCenterPanel
@onready var boss_panel: PanelContainer = $RootControl/BossPanel
@onready var synergy_panel: PanelContainer = $RootControl/TopRightPanel
@onready var onboarding_panel: PanelContainer = $RootControl/OnboardingToastPanel
@onready var onboarding_label: Label = $RootControl/OnboardingToastPanel/OnboardingLabel
@onready var controls_panel: PanelContainer = $RootControl/BottomControlsPanel
@onready var hint_label: Label = $RootControl/BottomControlsPanel/HintLabel

@onready var hp_label: Label = $RootControl/TopLeftPanel/VBox/HPLabel
@onready var hp_bar: ProgressBar = $RootControl/TopLeftPanel/VBox/HPBar
@onready var parts_label: Label = $RootControl/TopLeftPanel/VBox/PartsLabel
@onready var mass_speed_label: Label = $RootControl/TopLeftPanel/VBox/MassSpeedLabel
@onready var evolution_label: Label = $RootControl/TopLeftPanel/VBox/EvolutionLabel
@onready var overload_label: Label = $RootControl/TopLeftPanel/VBox/OverloadLabel
@onready var momentum_label: Label = $RootControl/TopLeftPanel/VBox/MomentumLabel
@onready var momentum_bar: ProgressBar = $RootControl/TopLeftPanel/VBox/MomentumBar
@onready var shrapnel_label: Label = $RootControl/TopLeftPanel/VBox/ShrapnelLabel
@onready var shrapnel_bar: ProgressBar = $RootControl/TopLeftPanel/VBox/ShrapnelBar
@onready var combo_panel: PanelContainer = $RootControl/ComboPanel
@onready var combo_label: Label = $RootControl/ComboPanel/VBox/ComboLabel
@onready var combo_bar: ProgressBar = $RootControl/ComboPanel/VBox/ComboBar

@onready var action_hotbar_panel: PanelContainer = $RootControl/ActionHotbarPanel
@onready var boost_slot: PanelContainer = $RootControl/ActionHotbarPanel/HBox/BoostSlot
@onready var boost_status_label: Label = $RootControl/ActionHotbarPanel/HBox/BoostSlot/VBox/StatusLabel
@onready var boost_bar: ProgressBar = $RootControl/ActionHotbarPanel/HBox/BoostSlot/VBox/Bar
@onready var space_slot: PanelContainer = $RootControl/ActionHotbarPanel/HBox/SpaceSlot
@onready var space_status_label: Label = $RootControl/ActionHotbarPanel/HBox/SpaceSlot/VBox/StatusLabel
@onready var space_bar: ProgressBar = $RootControl/ActionHotbarPanel/HBox/SpaceSlot/VBox/Bar
@onready var q_slot: PanelContainer = $RootControl/ActionHotbarPanel/HBox/QSlot
@onready var q_title_label: Label = $RootControl/ActionHotbarPanel/HBox/QSlot/VBox/TitleLabel
@onready var q_status_label: Label = $RootControl/ActionHotbarPanel/HBox/QSlot/VBox/StatusLabel
@onready var q_bar: ProgressBar = $RootControl/ActionHotbarPanel/HBox/QSlot/VBox/Bar
@onready var e_slot: PanelContainer = $RootControl/ActionHotbarPanel/HBox/ESlot
@onready var e_title_label: Label = $RootControl/ActionHotbarPanel/HBox/ESlot/VBox/TitleLabel
@onready var e_status_label: Label = $RootControl/ActionHotbarPanel/HBox/ESlot/VBox/StatusLabel
@onready var e_bar: ProgressBar = $RootControl/ActionHotbarPanel/HBox/ESlot/VBox/Bar
@onready var r_slot: PanelContainer = $RootControl/ActionHotbarPanel/HBox/RSlot
@onready var r_title_label: Label = $RootControl/ActionHotbarPanel/HBox/RSlot/VBox/TitleLabel
@onready var r_status_label: Label = $RootControl/ActionHotbarPanel/HBox/RSlot/VBox/StatusLabel
@onready var r_bar: ProgressBar = $RootControl/ActionHotbarPanel/HBox/RSlot/VBox/Bar

@onready var wave_label: Label = $RootControl/TopCenterPanel/VBox/WaveLabel
@onready var enemies_label: Label = $RootControl/TopCenterPanel/VBox/EnemiesLabel
@onready var toast_label: Label = $RootControl/SynergyToastLabel

@onready var boss_name_label: Label = $RootControl/BossPanel/VBox/BossNameLabel
@onready var boss_phase_label: Label = $RootControl/BossPanel/VBox/BossPhaseLabel
@onready var boss_hp_bar: ProgressBar = $RootControl/BossPanel/VBox/BossHPBar
@onready var boss_phase_markers: Control = $RootControl/BossPanel/VBox/BossHPBar/PhaseMarkers

@onready var shards_label: Label = $RootControl/TopRightPanel/VBox/ShardsLabel
@onready var strongholds_label: Label = $RootControl/TopRightPanel/VBox/StrongholdsLabel
@onready var synergies_label: Label = $RootControl/TopRightPanel/VBox/SynergiesLabel
@onready var minimap_panel: PanelContainer = $RootControl/MinimapPanel
@onready var minimap_holder: CenterContainer = $RootControl/MinimapPanel/MinimapHolder
@onready var world_event_banner: PanelContainer = $RootControl/WorldEventBanner
@onready var event_title_label: Label = $RootControl/WorldEventBanner/VBox/EventTitleLabel
@onready var event_sub_label: Label = $RootControl/WorldEventBanner/VBox/EventSubLabel

@onready var upgrade_overlay: ColorRect = $RootControl/UpgradeOverlay
@onready var upgrade_panel: PanelContainer = $RootControl/UpgradeOverlay/Center/Panel
@onready var upgrade_subtitle: Label = $RootControl/UpgradeOverlay/Center/Panel/VBox/SubtitleLabel
@onready var upgrade_cards_box: HBoxContainer = $RootControl/UpgradeOverlay/Center/Panel/VBox/CardsBox

@onready var pause_overlay: ColorRect = $RootControl/PauseOverlay
@onready var pause_panel: PanelContainer = $RootControl/PauseOverlay/Center/Panel
@onready var pause_mission_label: Label = $RootControl/PauseOverlay/Center/Panel/VBox/PauseMissionLabel
@onready var volume_label: Label = $RootControl/PauseOverlay/Center/Panel/VBox/VolLabel
@onready var volume_slider: HSlider = $RootControl/PauseOverlay/Center/Panel/VBox/VolumeSlider
@onready var resume_button: Button = $RootControl/PauseOverlay/Center/Panel/VBox/ResumeButton
@onready var pause_restart_button: Button = $RootControl/PauseOverlay/Center/Panel/VBox/RestartButton
@onready var pause_menu_button: Button = $RootControl/PauseOverlay/Center/Panel/VBox/MenuButton

@onready var victory_overlay: ColorRect = $RootControl/VictoryOverlay
@onready var victory_panel: PanelContainer = $RootControl/VictoryOverlay/Center/Panel
@onready var victory_stats_label: Label = $RootControl/VictoryOverlay/Center/Panel/VBox/VictoryStatsLabel
@onready var next_mission_button: Button = $RootControl/VictoryOverlay/Center/Panel/VBox/NextMissionButton
@onready var victory_retry_button: Button = $RootControl/VictoryOverlay/Center/Panel/VBox/RetryButton
@onready var victory_menu_button: Button = $RootControl/VictoryOverlay/Center/Panel/VBox/MenuButton

@onready var game_over_overlay: ColorRect = $RootControl/GameOverOverlay
@onready var game_over_panel: PanelContainer = $RootControl/GameOverOverlay/Center/Panel
@onready var game_over_mission_label: Label = $RootControl/GameOverOverlay/Center/Panel/VBox/GameOverMissionLabel
@onready var game_over_stats_label: Label = $RootControl/GameOverOverlay/Center/Panel/VBox/StatsLabel
@onready var restart_button: Button = $RootControl/GameOverOverlay/Center/Panel/VBox/RestartButton
@onready var game_over_menu_button: Button = $RootControl/GameOverOverlay/Center/Panel/VBox/MenuButton

var _upgrade_pool: Array[UpgradeData] = []
var _current_offered_upgrades: Array[UpgradeData] = []
var _toast_tween: Tween = null
var _onboarding_tween: Tween = null
var _event_tween: Tween = null
var _minimap_widget: Control = null
var _temp_armor: float = 0.0
var _total_shards: int = 0
var _boss_phase_count: int = 0
var _is_transitioning: bool = false
var _current_mission_label_text: String = ""
var _slot_style_locked: StyleBoxFlat = null
var _slot_style_cooling: StyleBoxFlat = null
var _slot_style_ready_map: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	upgrade_overlay.visible = false
	pause_overlay.visible = false
	victory_overlay.visible = false
	game_over_overlay.visible = false
	boss_panel.visible = false
	onboarding_panel.visible = false
	toast_label.modulate.a = 0.0

	for path: String in UPGRADE_PATHS:
		var res: Resource = load(path)
		if is_instance_valid(res) and res is UpgradeData:
			var upg: UpgradeData = res as UpgradeData
			_upgrade_pool.append(upg)

	_apply_medieval_styles()
	_apply_overlay_button_styles()
	_mount_minimap_widget()

	volume_slider.value = SoundManager.master_volume
	_update_volume_label(SoundManager.master_volume)

	var current_mission: MissionData = MissionManager.get_current_mission()
	_current_mission_label_text = "Mission %d: %s" % [current_mission.mission_id, current_mission.title]
	pause_mission_label.text = _current_mission_label_text
	game_over_mission_label.text = _current_mission_label_text
	if current_mission.mission_id == 1:
		_show_onboarding_toast()

	EventBus.core_stats_changed.connect(_on_core_stats_changed)
	EventBus.temp_armor_changed.connect(_on_temp_armor_changed)
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.enemy_count_changed.connect(_on_enemy_count_changed)
	EventBus.xp_gained.connect(_on_xp_gained)
	EventBus.synergies_updated.connect(_on_synergies_updated)
	EventBus.synergy_activated.connect(_on_synergy_activated)
	EventBus.wave_completed.connect(_on_wave_completed)
	EventBus.boss_wave_triggered.connect(_on_boss_wave_triggered)
	EventBus.boss_spawned.connect(_on_boss_spawned)
	EventBus.boss_hp_changed.connect(_on_boss_hp_changed)
	EventBus.boss_defeated.connect(_on_boss_defeated)
	EventBus.mission_completed.connect(_on_mission_completed)
	EventBus.game_over.connect(_on_game_over)
	EventBus.combo_updated.connect(_on_combo_updated)
	EventBus.momentum_updated.connect(_on_momentum_updated)
	EventBus.world_event_toast.connect(_on_world_event_toast)
	EventBus.stronghold_progress_changed.connect(_on_stronghold_progress_changed)
	EventBus.speed_boost_changed.connect(_on_speed_boost_changed)
	EventBus.overload_changed.connect(_on_overload_changed)
	EventBus.core_evolution_changed.connect(_on_core_evolution_changed)
	EventBus.active_abilities_updated.connect(_on_active_abilities_updated)
	EventBus.ability_triggered.connect(_on_ability_triggered)

	resume_button.pressed.connect(_toggle_pause)
	volume_slider.value_changed.connect(_on_volume_changed)
	pause_restart_button.pressed.connect(_on_restart_pressed)
	pause_menu_button.pressed.connect(_on_return_to_menu_pressed)
	next_mission_button.pressed.connect(_on_next_mission_pressed)
	victory_retry_button.pressed.connect(_on_restart_pressed)
	victory_menu_button.pressed.connect(_on_return_to_menu_pressed)
	restart_button.pressed.connect(_on_restart_pressed)
	game_over_menu_button.pressed.connect(_on_return_to_menu_pressed)


func _unhandled_input(event: InputEvent) -> void:
	if _is_transitioning:
		return

	if upgrade_overlay.visible:
		if is_instance_valid(event) and event is InputEventKey:
			var key_event: InputEventKey = event as InputEventKey
			if key_event.pressed and not key_event.echo:
				var pick_index: int = _get_upgrade_hotkey_index(key_event)
				if pick_index >= 0 and pick_index < _current_offered_upgrades.size():
					get_viewport().set_input_as_handled()
					_on_upgrade_chosen(_current_offered_upgrades[pick_index])
		return

	if event.is_action_pressed("pause_menu"):
		if game_over_overlay.visible or victory_overlay.visible:
			return
		get_viewport().set_input_as_handled()
		_toggle_pause()


func _get_upgrade_hotkey_index(key_event: InputEventKey) -> int:
	var code: Key = key_event.keycode
	if code == KEY_NONE:
		code = key_event.physical_keycode
	match code:
		KEY_1, KEY_KP_1:
			return 0
		KEY_2, KEY_KP_2:
			return 1
		KEY_3, KEY_KP_3:
			return 2
	return -1


func _toggle_pause() -> void:
	if _is_transitioning:
		return
	SoundManager.play_sfx("ui_click", -3.0, false)
	var will_pause: bool = not pause_overlay.visible
	pause_overlay.visible = will_pause
	if is_inside_tree() and get_tree() != null:
		get_tree().paused = will_pause
	SoundManager.set_magnet_hum_active(false)
	if will_pause:
		resume_button.grab_focus()


func _on_volume_changed(val: float) -> void:
	SoundManager.set_master_volume(val)
	_update_volume_label(val)


func _update_volume_label(val: float) -> void:
	volume_label.text = "Gesamtlautstaerke: %d%%" % int(round(clampf(val, 0.0, 1.0) * 100.0))


func _apply_medieval_styles() -> void:
	var panel_style: StyleBoxFlat = _make_panel_style(Color(0.11, 0.125, 0.145, 0.88), Color(0.878, 0.682, 0.235, 0.78))
	stats_panel.add_theme_stylebox_override("panel", panel_style)
	wave_panel.add_theme_stylebox_override("panel", panel_style)
	synergy_panel.add_theme_stylebox_override("panel", panel_style)
	combo_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.14, 0.10, 0.07, 0.90), Color(1.0, 0.78, 0.26, 0.88)))
	minimap_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.07, 0.09, 0.84), Color(0.878, 0.682, 0.235, 0.85)))
	world_event_banner.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.10, 0.13, 0.94), Color(1.0, 0.84, 0.34, 0.92)))
	boss_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.16, 0.08, 0.09, 0.92), Color(0.88, 0.28, 0.25, 0.9)))
	onboarding_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.10, 0.12, 0.15, 0.92), Color(0.95, 0.76, 0.30, 0.9)))
	action_hotbar_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.095, 0.12, 0.90), Color(0.878, 0.682, 0.235, 0.80)))
	controls_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.1, 0.12, 0.78), Color(0.45, 0.5, 0.55, 0.55)))

	var slot_style: StyleBoxFlat = _make_button_style(Color(0.12, 0.14, 0.18, 0.94), Color(0.42, 0.48, 0.56, 0.75), 1)
	_slot_style_locked = _make_button_style(Color(0.10, 0.11, 0.14, 0.88), Color(0.34, 0.37, 0.42, 0.65), 1)
	_slot_style_cooling = _make_button_style(Color(0.11, 0.13, 0.16, 0.92), Color(0.45, 0.48, 0.54, 0.75), 1)
	_slot_style_ready_map["Q"] = _make_button_style(Color(0.14, 0.17, 0.21, 0.96), Color(1.0, 0.48, 0.20, 0.92), 2)
	_slot_style_ready_map["E"] = _make_button_style(Color(0.14, 0.17, 0.21, 0.96), Color(0.95, 0.78, 0.26, 0.92), 2)
	_slot_style_ready_map["R"] = _make_button_style(Color(0.14, 0.17, 0.21, 0.96), Color(0.32, 0.86, 1.0, 0.92), 2)
	boost_slot.add_theme_stylebox_override("panel", _make_button_style(Color(0.14, 0.14, 0.10, 0.94), Color(0.95, 0.76, 0.26, 0.85), 1))
	space_slot.add_theme_stylebox_override("panel", _make_button_style(Color(0.10, 0.15, 0.20, 0.94), Color(0.28, 0.75, 0.98, 0.85), 1))
	q_slot.add_theme_stylebox_override("panel", slot_style)
	e_slot.add_theme_stylebox_override("panel", slot_style)
	r_slot.add_theme_stylebox_override("panel", slot_style)

	var modal_style: StyleBoxFlat = _make_panel_style(Color(0.10, 0.115, 0.135, 0.96), Color(0.878, 0.682, 0.235, 0.85))
	upgrade_panel.add_theme_stylebox_override("panel", modal_style)
	pause_panel.add_theme_stylebox_override("panel", modal_style)
	victory_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.14, 0.11, 0.96), Color(0.35, 0.88, 0.45, 0.9)))
	game_over_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.15, 0.08, 0.09, 0.96), Color(0.85, 0.25, 0.25, 0.9)))

	var bar_bg: StyleBoxFlat = _make_bar_style(Color(0.06, 0.07, 0.085, 0.92))
	hp_bar.add_theme_stylebox_override("background", bar_bg)
	boss_hp_bar.add_theme_stylebox_override("background", _make_bar_style(Color(0.10, 0.04, 0.05, 0.95)))
	shrapnel_bar.add_theme_stylebox_override("background", bar_bg)
	momentum_bar.add_theme_stylebox_override("background", bar_bg)
	combo_bar.add_theme_stylebox_override("background", bar_bg)

	hp_bar.add_theme_stylebox_override("fill", _make_bar_style(Color(0.76, 0.24, 0.24, 1.0)))
	boss_hp_bar.add_theme_stylebox_override("fill", _make_bar_style(Color(0.88, 0.22, 0.20, 1.0)))
	shrapnel_bar.add_theme_stylebox_override("fill", _make_bar_style(Color(0.22, 0.714, 1.0, 1.0)))
	momentum_bar.add_theme_stylebox_override("fill", _make_bar_style(Color(0.98, 0.68, 0.22, 1.0)))
	combo_bar.add_theme_stylebox_override("fill", _make_bar_style(Color(1.0, 0.85, 0.28, 1.0)))
	boost_bar.add_theme_stylebox_override("background", bar_bg)
	space_bar.add_theme_stylebox_override("background", bar_bg)
	q_bar.add_theme_stylebox_override("background", bar_bg)
	e_bar.add_theme_stylebox_override("background", bar_bg)
	r_bar.add_theme_stylebox_override("background", bar_bg)
	boost_bar.add_theme_stylebox_override("fill", _make_bar_style(Color(0.98, 0.76, 0.24, 1.0)))
	space_bar.add_theme_stylebox_override("fill", _make_bar_style(Color(0.22, 0.74, 1.0, 1.0)))
	q_bar.add_theme_stylebox_override("fill", _make_bar_style(Color(1.0, 0.46, 0.18, 1.0)))
	e_bar.add_theme_stylebox_override("fill", _make_bar_style(Color(0.86, 0.76, 0.30, 1.0)))
	r_bar.add_theme_stylebox_override("fill", _make_bar_style(Color(0.32, 0.84, 1.0, 1.0)))


func _mount_minimap_widget() -> void:
	if minimap_holder == null or not is_instance_valid(minimap_holder):
		return
	var script_res: Resource = load(MINIMAP_SCRIPT_PATH)
	if not is_instance_valid(script_res) or not (script_res is Script):
		return
	var ctrl: Control = (script_res as Script).new() as Control
	if ctrl != null:
		minimap_holder.add_child(ctrl)
		_minimap_widget = ctrl


func get_minimap_widget() -> Control:
	return _minimap_widget


func _apply_overlay_button_styles() -> void:
	var gold_accent: Color = Color(0.878, 0.682, 0.235, 0.92)
	var steel_accent: Color = Color(0.45, 0.65, 0.85, 0.85)
	var muted_accent: Color = Color(0.55, 0.58, 0.64, 0.78)
	var victory_accent: Color = Color(0.35, 0.88, 0.45, 0.92)
	var danger_accent: Color = Color(0.85, 0.30, 0.28, 0.92)

	_style_button(resume_button, gold_accent)
	_style_button(pause_restart_button, steel_accent)
	_style_button(pause_menu_button, muted_accent)

	_style_button(next_mission_button, victory_accent)
	_style_button(victory_retry_button, gold_accent)
	_style_button(victory_menu_button, muted_accent)

	_style_button(restart_button, danger_accent)
	_style_button(game_over_menu_button, muted_accent)


func _style_button(btn: Button, accent: Color) -> void:
	var normal_sb: StyleBoxFlat = _make_button_style(Color(0.14, 0.16, 0.19, 0.95), Color(accent.r, accent.g, accent.b, 0.72), 1)
	var hover_sb: StyleBoxFlat = _make_button_style(Color(0.20, 0.23, 0.27, 0.98), accent, 2)
	var pressed_sb: StyleBoxFlat = _make_button_style(Color(0.10, 0.12, 0.14, 0.98), accent, 2)
	var focus_sb: StyleBoxFlat = _make_button_style(Color(0.18, 0.20, 0.24, 0.96), Color(1.0, 0.92, 0.60, 0.95), 2)
	var disabled_sb: StyleBoxFlat = _make_button_style(Color(0.10, 0.11, 0.12, 0.70), Color(0.32, 0.34, 0.38, 0.50), 1)

	btn.add_theme_stylebox_override("normal", normal_sb)
	btn.add_theme_stylebox_override("hover", hover_sb)
	btn.add_theme_stylebox_override("pressed", pressed_sb)
	btn.add_theme_stylebox_override("focus", focus_sb)
	btn.add_theme_stylebox_override("disabled", disabled_sb)
	btn.add_theme_color_override("font_color", Color(0.95, 0.95, 0.92, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.94, 0.72, 1.0))
	btn.add_theme_color_override("font_focus_color", Color(1.0, 0.94, 0.72, 1.0))


func _make_button_style(bg: Color, border: Color, border_width: int) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = border_width
	sb.border_width_top = border_width
	sb.border_width_right = border_width
	sb.border_width_bottom = border_width
	sb.corner_radius_top_left = 6
	sb.corner_radius_top_right = 6
	sb.corner_radius_bottom_left = 6
	sb.corner_radius_bottom_right = 6
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _make_bar_style(bg: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.corner_radius_top_left = 4
	sb.corner_radius_top_right = 4
	sb.corner_radius_bottom_left = 4
	sb.corner_radius_bottom_right = 4
	return sb


func _make_panel_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 3
	sb.corner_radius_top_left = 6
	sb.corner_radius_top_right = 6
	sb.corner_radius_bottom_left = 6
	sb.corner_radius_bottom_right = 6
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.48)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0.0, 2.0)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


func _show_onboarding_toast() -> void:
	onboarding_label.text = MISSION_1_ONBOARDING_TEXT
	onboarding_panel.visible = true
	onboarding_panel.modulate.a = 0.0
	if _onboarding_tween != null and _onboarding_tween.is_running():
		_onboarding_tween.kill()
	_onboarding_tween = create_tween()
	_onboarding_tween.tween_property(onboarding_panel, "modulate:a", 1.0, 0.35)
	_onboarding_tween.tween_interval(8.5)
	_onboarding_tween.tween_property(onboarding_panel, "modulate:a", 0.0, 1.1)
	_onboarding_tween.tween_callback(func() -> void:
		if is_instance_valid(onboarding_panel):
			onboarding_panel.visible = false
	)


func _on_core_stats_changed(
	current_hp: float,
	max_hp: float,
	total_mass: float,
	speed_ratio: float,
	attached_count: int,
	max_sockets: int,
	shrapnel_cd_ratio: float
) -> void:
	hp_bar.max_value = max_hp
	hp_bar.value = current_hp
	var armor_txt: String = "  (+%d Schild)" % int(ceil(_temp_armor)) if _temp_armor > 0.5 else ""
	hp_label.text = "Kern-HP: %d / %d%s" % [int(ceil(current_hp)), int(max_hp), armor_txt]
	parts_label.text = "Bauteile: %d / %d" % [attached_count, max_sockets]
	mass_speed_label.text = "Masse: %d kg  |  Tempo: %d%%" % [int(round(total_mass)), int(round(speed_ratio * 100.0))]
	shrapnel_bar.value = shrapnel_cd_ratio * 100.0
	space_bar.value = shrapnel_cd_ratio * 100.0
	if shrapnel_cd_ratio >= 0.99 and attached_count > 0:
		shrapnel_label.text = "[LEERTASTE] Salve (Tap) / Nova (Halten)"
		space_status_label.text = "Salve / Nova BEREIT"
		hint_label.text = "[WASD] Rollen  |  [Shift] Boost  |  [RMB] Magnet  |  [Space] Salve/Nova BEREIT  |  [Q/E/R] Skills  |  [ESC] Pause"
	elif attached_count <= 0:
		shrapnel_label.text = "[LEERTASTE] Keine Teile angedockt"
		space_status_label.text = "Teile sammeln!"
		hint_label.text = "[WASD] Rollen  |  [Shift] Boost  |  [RMB] Magnet  |  [Space] Salve/Nova  |  [Q/E/R] Skills  |  [ESC] Pause"
	else:
		var pct: int = int(round(shrapnel_cd_ratio * 100.0))
		shrapnel_label.text = "[LEERTASTE] Runen-Salve laedt (%d%%)" % pct
		space_status_label.text = "Laedt %d%%" % pct
		hint_label.text = "[WASD] Rollen  |  [Shift] Boost  |  [RMB] Magnet  |  [Space] Salve/Nova: %d%%  |  [Q/E/R] Skills  |  [ESC] Pause" % pct


func _on_temp_armor_changed(current_armor: float) -> void:
	_temp_armor = current_armor


func _on_speed_boost_changed(stamina_ratio: float, is_boosting: bool, is_exhausted: bool) -> void:
	boost_bar.value = clampf(stamina_ratio, 0.0, 1.0) * 100.0
	if is_boosting:
		boost_status_label.text = "AKTIV!"
		boost_status_label.add_theme_color_override("font_color", Color(1.0, 0.92, 0.42, 1.0))
	elif is_exhausted:
		boost_status_label.text = "ERSCHOEPFT"
		boost_status_label.add_theme_color_override("font_color", Color(1.0, 0.38, 0.28, 1.0))
	else:
		boost_status_label.text = "%d%% Bereit" % int(round(clampf(stamina_ratio, 0.0, 1.0) * 100.0))
		boost_status_label.add_theme_color_override("font_color", Color(0.88, 0.90, 0.94, 1.0))


func _on_overload_changed(overload_level: int, _overload_ratio: float, attached_count: int) -> void:
	if overload_level <= 0:
		overload_label.visible = false
	elif overload_level == 1:
		overload_label.visible = true
		overload_label.text = "BELASTUNG: SCHWER (%d Teile, +Drift)" % attached_count
		overload_label.add_theme_color_override("font_color", Color(1.0, 0.74, 0.25, 1.0))
	else:
		overload_label.visible = true
		overload_label.text = "UEBERLADEN! (%d Teile, Teile brechen!)" % attached_count
		overload_label.add_theme_color_override("font_color", Color(1.0, 0.28, 0.22, 1.0))


func _on_core_evolution_changed(stage: int, dominant_theme: String, aura_color: Color) -> void:
	var names: Array[String] = ["Roh", "Erwacht", "Runen-Panzer", "Koloss", "Kriegsgott"]
	var sname: String = names[clampi(stage, 0, names.size() - 1)]
	evolution_label.text = "Runenstein: Stufe %d (%s | %s)" % [stage, sname, dominant_theme]
	evolution_label.add_theme_color_override("font_color", aura_color.lightened(0.25))


func _on_active_abilities_updated(slots: Array[Dictionary]) -> void:
	for spec: Dictionary in slots:
		var slot_key: String = str(spec.get("slot", ""))
		var unlocked: bool = bool(spec.get("unlocked", false))
		var aname: String = str(spec.get("name", ""))
		var req: String = str(spec.get("req", ""))
		var cd_rem: float = float(spec.get("cd_remaining", 0.0))
		var cd_ratio: float = float(spec.get("cd_ratio", 0.0))

		var slot_panel: PanelContainer = null
		var t_lbl: Label = null
		var s_lbl: Label = null
		var bar: ProgressBar = null
		var accent: Color = Color(0.95, 0.76, 0.28, 0.90)
		match slot_key:
			"Q":
				slot_panel = q_slot; t_lbl = q_title_label; s_lbl = q_status_label; bar = q_bar
				accent = Color(1.0, 0.48, 0.20, 0.92)
			"E":
				slot_panel = e_slot; t_lbl = e_title_label; s_lbl = e_status_label; bar = e_bar
				accent = Color(0.95, 0.78, 0.26, 0.92)
			"R":
				slot_panel = r_slot; t_lbl = r_title_label; s_lbl = r_status_label; bar = r_bar
				accent = Color(0.32, 0.86, 1.0, 0.92)
		if slot_panel == null or t_lbl == null or s_lbl == null or bar == null:
			continue

		if unlocked:
			t_lbl.text = "[%s] %s" % [slot_key, aname]
			t_lbl.add_theme_color_override("font_color", accent.lightened(0.18))
			if cd_rem <= 0.05:
				s_lbl.text = "BEREIT"
				s_lbl.add_theme_color_override("font_color", Color(0.45, 0.96, 0.56, 1.0))
				bar.value = 100.0
				var ready_style: StyleBoxFlat = _slot_style_ready_map.get(slot_key, _slot_style_cooling) as StyleBoxFlat
				if ready_style != null:
					slot_panel.add_theme_stylebox_override("panel", ready_style)
			else:
				s_lbl.text = "%.1fs" % cd_rem
				s_lbl.add_theme_color_override("font_color", Color(0.86, 0.84, 0.76, 1.0))
				bar.value = cd_ratio * 100.0
				if _slot_style_cooling != null:
					slot_panel.add_theme_stylebox_override("panel", _slot_style_cooling)
		else:
			t_lbl.text = "[%s] %s" % [slot_key, aname]
			t_lbl.add_theme_color_override("font_color", Color(0.62, 0.65, 0.70, 1.0))
			s_lbl.text = req
			s_lbl.add_theme_color_override("font_color", Color(0.55, 0.58, 0.64, 1.0))
			bar.value = 0.0
			if _slot_style_locked != null:
				slot_panel.add_theme_stylebox_override("panel", _slot_style_locked)


func _on_ability_triggered(slot_key: String, _ability_id: String, display_name: String) -> void:
	_show_toast("[%s] %s!" % [slot_key, display_name])


func _on_wave_started(wave_number: int, wave_title: String, total_enemies: int) -> void:
	wave_label.text = "WELLE %d  —  %s" % [wave_number, wave_title]
	enemies_label.text = "Gegner verbleibend: %d" % total_enemies


func _on_enemy_count_changed(remaining: int) -> void:
	enemies_label.text = "Gegner verbleibend: %d" % remaining


func _on_xp_gained(_amount: int, total_shards: int) -> void:
	_total_shards = total_shards
	shards_label.text = "Runen-Splitter: %d" % total_shards


func _on_stronghold_progress_changed(destroyed: int, total: int) -> void:
	if total <= 0:
		strongholds_label.text = "Festungen: keine"
	else:
		strongholds_label.text = "Festungen: %d / %d geschleift" % [destroyed, total]


func _on_momentum_updated(momentum_ratio: float, is_overdrive: bool) -> void:
	var pct: int = int(round(clampf(momentum_ratio, 0.0, 1.0) * 100.0))
	var mult: float = 1.0 + clampf(momentum_ratio, 0.0, 1.0) * 1.2
	momentum_bar.value = float(pct)
	var suffix: String = "  [SCHREIN OVERDRIVE!]" if is_overdrive else ""
	momentum_label.text = "Schwung: %d%%  (%.1fx Wucht)%s" % [pct, mult, suffix]


func _on_combo_updated(combo_count: int, multiplier: float, timer_ratio: float) -> void:
	if combo_count <= 1:
		combo_panel.visible = false
		return
	combo_panel.visible = true
	combo_label.text = "VERWUESTUNG: %dx  (%.1fx Splitter)" % [combo_count, multiplier]
	combo_bar.value = clampf(timer_ratio, 0.0, 1.0) * 100.0


func _on_world_event_toast(title: String, subtitle: String, accent_color: Color) -> void:
	event_title_label.text = title
	event_title_label.add_theme_color_override("font_color", accent_color)
	event_sub_label.text = subtitle
	world_event_banner.visible = true
	world_event_banner.modulate.a = 0.0
	if _event_tween != null and _event_tween.is_running():
		_event_tween.kill()
	_event_tween = create_tween()
	_event_tween.tween_property(world_event_banner, "modulate:a", 1.0, 0.22)
	_event_tween.tween_interval(3.0)
	_event_tween.tween_property(world_event_banner, "modulate:a", 0.0, 0.55)
	_event_tween.tween_callback(func() -> void:
		if is_instance_valid(world_event_banner):
			world_event_banner.visible = false
	)


func _on_synergies_updated(
	active_synergies: Array[Dictionary],
	stone_count: int,
	burning_wood_count: int,
	trebuchet_count: int,
	spear_count: int
) -> void:
	var lines: PackedStringArray = PackedStringArray()
	lines.append("Steine: %d/10 | Speere: %d/2 | Brand: %d | Tribok: %d" % [stone_count, spear_count, burning_wood_count, trebuchet_count])
	if active_synergies.is_empty():
		lines.append("Keine aktive Synergie")
	else:
		for syn: Dictionary in active_synergies:
			var syn_name: String = str(syn.get("name", "Synergie"))
			lines.append("[AKTIV] %s" % syn_name)
	synergies_label.text = "\n".join(lines)


func _on_synergy_activated(_synergy_id: String, display_name: String, description: String) -> void:
	_show_toast("SYNERGIE: %s\n%s" % [display_name, description])


func _show_toast(msg: String) -> void:
	toast_label.text = msg
	if _toast_tween != null and _toast_tween.is_running():
		_toast_tween.kill()
	toast_label.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.4)
	_toast_tween.tween_property(toast_label, "modulate:a", 0.0, 0.7)


func _on_boss_wave_triggered(_boss_data_path: String) -> void:
	wave_label.text = "BOSSKAMPF!"
	enemies_label.text = "Besiege den Missions-Boss!"
	_show_toast("ACHTUNG: DER BOSS NAHT!")


func _on_boss_spawned(boss_name: String, boss_title: String, max_hp: float, phase_count: int) -> void:
	boss_panel.visible = true
	var clean_title: String = boss_title.strip_edges()
	boss_name_label.text = "%s — %s" % [boss_name, clean_title] if not clean_title.is_empty() else boss_name
	var total_phases: int = maxi(phase_count, 1)
	_update_boss_phase_markers(total_phases)
	boss_hp_bar.max_value = maxf(max_hp, 1.0)
	boss_hp_bar.value = max_hp
	_update_boss_phase_label(max_hp, max_hp, 1, total_phases)


func _on_boss_hp_changed(current_hp: float, max_hp: float, phase: int, phase_count: int) -> void:
	var total_phases: int = maxi(phase_count, 1)
	if _boss_phase_count != total_phases:
		_update_boss_phase_markers(total_phases)
	boss_hp_bar.max_value = maxf(max_hp, 1.0)
	boss_hp_bar.value = clampf(current_hp, 0.0, maxf(max_hp, 1.0))
	_update_boss_phase_label(current_hp, max_hp, phase, total_phases)


func _update_boss_phase_label(current_hp: float, max_hp: float, phase: int, total_phases: int) -> void:
	var safe_max: float = maxf(max_hp, 1.0)
	var safe_cur: float = clampf(current_hp, 0.0, safe_max)
	var pct: int = int(round((safe_cur / safe_max) * 100.0))
	var safe_phase: int = clampi(phase, 1, total_phases)
	boss_phase_label.text = "Phase %d / %d  —  %d / %d HP (%d%%)" % [safe_phase, total_phases, int(ceil(safe_cur)), int(ceil(safe_max)), pct]
	if safe_phase >= 3:
		boss_phase_label.add_theme_color_override("font_color", Color(1.0, 0.45, 0.35, 1.0))
	elif safe_phase == 2:
		boss_phase_label.add_theme_color_override("font_color", Color(1.0, 0.78, 0.38, 1.0))
	else:
		boss_phase_label.add_theme_color_override("font_color", Color(0.92, 0.90, 0.86, 1.0))


func _update_boss_phase_markers(phase_count: int) -> void:
	_boss_phase_count = phase_count
	for child: Node in boss_phase_markers.get_children():
		child.queue_free()

	var thresholds: Array[float] = []
	if phase_count == 2:
		thresholds.append(0.50)
	elif phase_count >= 3:
		thresholds.append(0.34)
		thresholds.append(0.67)

	for ratio: float in thresholds:
		var tick_outer: ColorRect = ColorRect.new()
		tick_outer.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tick_outer.color = Color(0.06, 0.03, 0.03, 0.92)
		tick_outer.anchor_left = ratio
		tick_outer.anchor_right = ratio
		tick_outer.anchor_top = 0.0
		tick_outer.anchor_bottom = 1.0
		tick_outer.offset_left = -2.0
		tick_outer.offset_right = 2.0
		tick_outer.offset_top = -1.0
		tick_outer.offset_bottom = 1.0

		var tick_inner: ColorRect = ColorRect.new()
		tick_inner.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tick_inner.color = Color(1.0, 0.90, 0.52, 0.95)
		tick_inner.set_anchors_preset(Control.PRESET_FULL_RECT)
		tick_inner.offset_left = 1.0
		tick_inner.offset_right = -1.0
		tick_inner.offset_top = 1.0
		tick_inner.offset_bottom = -1.0
		tick_outer.add_child(tick_inner)

		boss_phase_markers.add_child(tick_outer)


func _on_boss_defeated(_boss_name: String) -> void:
	if not is_inside_tree() or get_tree() == null:
		return
	var remaining: Array[Node] = get_tree().get_nodes_in_group("bosses")
	if remaining.is_empty():
		boss_panel.visible = false


func _on_mission_completed(mission_id: int, mission_title: String, reward_text: String) -> void:
	Engine.time_scale = 1.0
	if is_inside_tree() and get_tree() != null:
		get_tree().paused = true
	SoundManager.set_magnet_hum_active(false)
	boss_panel.visible = false
	pause_overlay.visible = false
	upgrade_overlay.visible = false
	victory_stats_label.text = "Mission %d: %s abgeschlossen!\n\nGesammelte Runen-Splitter: %d\nBelohnung: %s" % [mission_id, mission_title, _total_shards, reward_text]
	var has_next: bool = MissionManager.has_next_mission()
	next_mission_button.visible = has_next
	victory_overlay.visible = true
	if has_next:
		next_mission_button.grab_focus()
	else:
		victory_retry_button.grab_focus()


func _on_wave_completed(wave_number: int) -> void:
	if is_inside_tree() and get_tree() != null:
		get_tree().paused = true
	SoundManager.set_magnet_hum_active(false)
	upgrade_subtitle.text = "Welle %d bezwungen! Waehle ein Upgrade (Taste [1], [2] oder [3]):" % wave_number
	_populate_upgrade_cards()
	upgrade_overlay.visible = true


func _populate_upgrade_cards() -> void:
	for child: Node in upgrade_cards_box.get_children():
		child.queue_free()
	_current_offered_upgrades.clear()

	var shuffled: Array[UpgradeData] = _upgrade_pool.duplicate()
	shuffled.shuffle()
	var offer_count: int = mini(3, shuffled.size())

	for i: int in range(offer_count):
		var upg: UpgradeData = shuffled[i]
		_current_offered_upgrades.append(upg)

		var card: PanelContainer = PanelContainer.new()
		card.custom_minimum_size = Vector2(240.0, 220.0)
		card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.14, 0.155, 0.18, 0.96), upg.accent_color))

		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 10)
		card.add_child(vbox)

		var header_row: HBoxContainer = HBoxContainer.new()
		header_row.add_theme_constant_override("separation", 8)
		vbox.add_child(header_row)

		var badge_lbl: Label = Label.new()
		badge_lbl.text = "[%d]" % (i + 1)
		badge_lbl.add_theme_font_size_override("font_size", 16)
		badge_lbl.add_theme_color_override("font_color", Color(1.0, 0.90, 0.50, 1.0))
		header_row.add_child(badge_lbl)

		var title_lbl: Label = Label.new()
		title_lbl.text = upg.title
		title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title_lbl.add_theme_font_size_override("font_size", 19)
		title_lbl.add_theme_color_override("font_color", upg.accent_color)
		title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		header_row.add_child(title_lbl)

		var desc_lbl: Label = Label.new()
		desc_lbl.text = upg.description
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vbox.add_child(desc_lbl)

		var btn: Button = Button.new()
		btn.text = "[%d] Runen-Segen waehlen" % (i + 1)
		btn.custom_minimum_size = Vector2(0.0, 40.0)
		_style_button(btn, upg.accent_color)
		btn.pressed.connect(func() -> void:
			_on_upgrade_chosen(upg)
		)
		vbox.add_child(btn)

		upgrade_cards_box.add_child(card)


func _on_upgrade_chosen(upg: UpgradeData) -> void:
	if not upgrade_overlay.visible:
		return
	SoundManager.play_sfx("ui_click", -3.0, false)
	upgrade_overlay.visible = false
	_current_offered_upgrades.clear()
	if is_inside_tree() and get_tree() != null:
		get_tree().paused = false
	EventBus.upgrade_selected.emit(upg)


func _on_game_over(wave_reached: int, enemies_killed: int, total_shards: int) -> void:
	Engine.time_scale = 1.0
	if is_inside_tree() and get_tree() != null:
		get_tree().paused = true
	SoundManager.set_magnet_hum_active(false)
	pause_overlay.visible = false
	upgrade_overlay.visible = false
	game_over_stats_label.text = "Erreichte Welle: %d\nBesiegte Gegner: %d\nGesammelte Runen-Splitter: %d" % [wave_reached, enemies_killed, total_shards]
	game_over_overlay.visible = true
	restart_button.grab_focus()


func _reset_tree_state() -> void:
	Engine.time_scale = 1.0
	if is_inside_tree() and get_tree() != null:
		get_tree().paused = false
	SoundManager.set_magnet_hum_active(false)


func _on_restart_pressed() -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	SoundManager.play_sfx("ui_click", -3.0, false)
	_reset_tree_state()
	if is_inside_tree() and get_tree() != null:
		get_tree().reload_current_scene()


func _on_next_mission_pressed() -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	SoundManager.play_sfx("ui_click", -3.0, false)
	_reset_tree_state()
	MissionManager.advance_to_next_mission()
	if is_inside_tree() and get_tree() != null:
		get_tree().reload_current_scene()


func _on_return_to_menu_pressed() -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	SoundManager.play_sfx("ui_click", -3.0, false)
	_reset_tree_state()
	if is_inside_tree() and get_tree() != null:
		get_tree().change_scene_to_file(MAIN_MENU_PATH)


func _exit_tree() -> void:
	if _toast_tween != null and _toast_tween.is_running():
		_toast_tween.kill()
	if _onboarding_tween != null and _onboarding_tween.is_running():
		_onboarding_tween.kill()
	if _event_tween != null and _event_tween.is_running():
		_event_tween.kill()
	_reset_tree_state()
	if EventBus.core_stats_changed.is_connected(_on_core_stats_changed):
		EventBus.core_stats_changed.disconnect(_on_core_stats_changed)
	if EventBus.temp_armor_changed.is_connected(_on_temp_armor_changed):
		EventBus.temp_armor_changed.disconnect(_on_temp_armor_changed)
	if EventBus.wave_started.is_connected(_on_wave_started):
		EventBus.wave_started.disconnect(_on_wave_started)
	if EventBus.enemy_count_changed.is_connected(_on_enemy_count_changed):
		EventBus.enemy_count_changed.disconnect(_on_enemy_count_changed)
	if EventBus.xp_gained.is_connected(_on_xp_gained):
		EventBus.xp_gained.disconnect(_on_xp_gained)
	if EventBus.synergies_updated.is_connected(_on_synergies_updated):
		EventBus.synergies_updated.disconnect(_on_synergies_updated)
	if EventBus.synergy_activated.is_connected(_on_synergy_activated):
		EventBus.synergy_activated.disconnect(_on_synergy_activated)
	if EventBus.wave_completed.is_connected(_on_wave_completed):
		EventBus.wave_completed.disconnect(_on_wave_completed)
	if EventBus.boss_wave_triggered.is_connected(_on_boss_wave_triggered):
		EventBus.boss_wave_triggered.disconnect(_on_boss_wave_triggered)
	if EventBus.boss_spawned.is_connected(_on_boss_spawned):
		EventBus.boss_spawned.disconnect(_on_boss_spawned)
	if EventBus.boss_hp_changed.is_connected(_on_boss_hp_changed):
		EventBus.boss_hp_changed.disconnect(_on_boss_hp_changed)
	if EventBus.boss_defeated.is_connected(_on_boss_defeated):
		EventBus.boss_defeated.disconnect(_on_boss_defeated)
	if EventBus.mission_completed.is_connected(_on_mission_completed):
		EventBus.mission_completed.disconnect(_on_mission_completed)
	if EventBus.game_over.is_connected(_on_game_over):
		EventBus.game_over.disconnect(_on_game_over)
	if EventBus.combo_updated.is_connected(_on_combo_updated):
		EventBus.combo_updated.disconnect(_on_combo_updated)
	if EventBus.momentum_updated.is_connected(_on_momentum_updated):
		EventBus.momentum_updated.disconnect(_on_momentum_updated)
	if EventBus.world_event_toast.is_connected(_on_world_event_toast):
		EventBus.world_event_toast.disconnect(_on_world_event_toast)
	if EventBus.stronghold_progress_changed.is_connected(_on_stronghold_progress_changed):
		EventBus.stronghold_progress_changed.disconnect(_on_stronghold_progress_changed)
	if EventBus.speed_boost_changed.is_connected(_on_speed_boost_changed):
		EventBus.speed_boost_changed.disconnect(_on_speed_boost_changed)
	if EventBus.overload_changed.is_connected(_on_overload_changed):
		EventBus.overload_changed.disconnect(_on_overload_changed)
	if EventBus.core_evolution_changed.is_connected(_on_core_evolution_changed):
		EventBus.core_evolution_changed.disconnect(_on_core_evolution_changed)
	if EventBus.active_abilities_updated.is_connected(_on_active_abilities_updated):
		EventBus.active_abilities_updated.disconnect(_on_active_abilities_updated)
	if EventBus.ability_triggered.is_connected(_on_ability_triggered):
		EventBus.ability_triggered.disconnect(_on_ability_triggered)
