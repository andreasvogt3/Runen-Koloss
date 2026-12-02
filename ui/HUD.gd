class_name HUD
extends CanvasLayer

## Kampagnen-HUD mit Boss-Leiste, Synergien, Upgrade-Auswahl, Pause-Menue, Sieg- und Game-Over-Screen.

const MAIN_MENU_PATH: String = "res://ui/MainMenu.tscn"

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
@onready var controls_panel: PanelContainer = $RootControl/BottomControlsPanel

@onready var hp_label: Label = $RootControl/TopLeftPanel/VBox/HPLabel
@onready var hp_bar: ProgressBar = $RootControl/TopLeftPanel/VBox/HPBar
@onready var parts_label: Label = $RootControl/TopLeftPanel/VBox/PartsLabel
@onready var mass_speed_label: Label = $RootControl/TopLeftPanel/VBox/MassSpeedLabel
@onready var shrapnel_label: Label = $RootControl/TopLeftPanel/VBox/ShrapnelLabel
@onready var shrapnel_bar: ProgressBar = $RootControl/TopLeftPanel/VBox/ShrapnelBar

@onready var wave_label: Label = $RootControl/TopCenterPanel/VBox/WaveLabel
@onready var enemies_label: Label = $RootControl/TopCenterPanel/VBox/EnemiesLabel
@onready var toast_label: Label = $RootControl/SynergyToastLabel

@onready var boss_name_label: Label = $RootControl/BossPanel/VBox/BossNameLabel
@onready var boss_phase_label: Label = $RootControl/BossPanel/VBox/BossPhaseLabel
@onready var boss_hp_bar: ProgressBar = $RootControl/BossPanel/VBox/BossHPBar

@onready var shards_label: Label = $RootControl/TopRightPanel/VBox/ShardsLabel
@onready var synergies_label: Label = $RootControl/TopRightPanel/VBox/SynergiesLabel

@onready var upgrade_overlay: ColorRect = $RootControl/UpgradeOverlay
@onready var upgrade_subtitle: Label = $RootControl/UpgradeOverlay/Center/Panel/VBox/SubtitleLabel
@onready var upgrade_cards_box: HBoxContainer = $RootControl/UpgradeOverlay/Center/Panel/VBox/CardsBox

@onready var pause_overlay: ColorRect = $RootControl/PauseOverlay
@onready var volume_slider: HSlider = $RootControl/PauseOverlay/Center/Panel/VBox/VolumeSlider
@onready var resume_button: Button = $RootControl/PauseOverlay/Center/Panel/VBox/ResumeButton
@onready var pause_restart_button: Button = $RootControl/PauseOverlay/Center/Panel/VBox/RestartButton
@onready var pause_menu_button: Button = $RootControl/PauseOverlay/Center/Panel/VBox/MenuButton

@onready var victory_overlay: ColorRect = $RootControl/VictoryOverlay
@onready var victory_stats_label: Label = $RootControl/VictoryOverlay/Center/Panel/VBox/VictoryStatsLabel
@onready var next_mission_button: Button = $RootControl/VictoryOverlay/Center/Panel/VBox/NextMissionButton
@onready var victory_menu_button: Button = $RootControl/VictoryOverlay/Center/Panel/VBox/MenuButton

@onready var game_over_overlay: ColorRect = $RootControl/GameOverOverlay
@onready var game_over_stats_label: Label = $RootControl/GameOverOverlay/Center/Panel/VBox/StatsLabel
@onready var restart_button: Button = $RootControl/GameOverOverlay/Center/Panel/VBox/RestartButton
@onready var game_over_menu_button: Button = $RootControl/GameOverOverlay/Center/Panel/VBox/MenuButton

var _upgrade_pool: Array[UpgradeData] = []
var _toast_tween: Tween = null
var _temp_armor: float = 0.0
var _total_shards: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	upgrade_overlay.visible = false
	pause_overlay.visible = false
	victory_overlay.visible = false
	game_over_overlay.visible = false
	boss_panel.visible = false
	toast_label.modulate.a = 0.0

	for path: String in UPGRADE_PATHS:
		var upg: UpgradeData = load(path) as UpgradeData
		if upg != null:
			_upgrade_pool.append(upg)

	_apply_medieval_styles()
	volume_slider.value = SoundManager.master_volume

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

	resume_button.pressed.connect(_toggle_pause)
	volume_slider.value_changed.connect(_on_volume_changed)
	pause_restart_button.pressed.connect(_on_restart_pressed)
	pause_menu_button.pressed.connect(_on_return_to_menu_pressed)
	next_mission_button.pressed.connect(_on_next_mission_pressed)
	victory_menu_button.pressed.connect(_on_return_to_menu_pressed)
	restart_button.pressed.connect(_on_restart_pressed)
	game_over_menu_button.pressed.connect(_on_return_to_menu_pressed)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("pause_menu"):
		if upgrade_overlay.visible or game_over_overlay.visible or victory_overlay.visible:
			return
		_toggle_pause()


func _toggle_pause() -> void:
	var will_pause: bool = not pause_overlay.visible
	pause_overlay.visible = will_pause
	get_tree().paused = will_pause
	SoundManager.set_magnet_hum_active(false)


func _on_volume_changed(val: float) -> void:
	SoundManager.set_master_volume(val)


func _apply_medieval_styles() -> void:
	var panel_style: StyleBoxFlat = _make_panel_style(Color(0.11, 0.125, 0.145, 0.88), Color(0.878, 0.682, 0.235, 0.78))
	stats_panel.add_theme_stylebox_override("panel", panel_style)
	wave_panel.add_theme_stylebox_override("panel", panel_style)
	synergy_panel.add_theme_stylebox_override("panel", panel_style)
	boss_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.16, 0.08, 0.09, 0.92), Color(0.88, 0.28, 0.25, 0.9)))
	controls_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.1, 0.12, 0.78), Color(0.45, 0.5, 0.55, 0.55)))
	var modal_style: StyleBoxFlat = _make_panel_style(Color(0.10, 0.115, 0.135, 0.96), Color(0.878, 0.682, 0.235, 0.85))
	($RootControl/UpgradeOverlay/Center/Panel as PanelContainer).add_theme_stylebox_override("panel", modal_style)
	($RootControl/PauseOverlay/Center/Panel as PanelContainer).add_theme_stylebox_override("panel", modal_style)
	($RootControl/VictoryOverlay/Center/Panel as PanelContainer).add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.14, 0.11, 0.96), Color(0.35, 0.88, 0.45, 0.9)))
	($RootControl/GameOverOverlay/Center/Panel as PanelContainer).add_theme_stylebox_override("panel", _make_panel_style(Color(0.15, 0.08, 0.09, 0.96), Color(0.85, 0.25, 0.25, 0.9)))

	var hp_fill: StyleBoxFlat = StyleBoxFlat.new()
	hp_fill.bg_color = Color(0.76, 0.24, 0.24, 1.0)
	hp_fill.corner_radius_top_left = 4
	hp_fill.corner_radius_top_right = 4
	hp_fill.corner_radius_bottom_left = 4
	hp_fill.corner_radius_bottom_right = 4
	hp_bar.add_theme_stylebox_override("fill", hp_fill)

	var boss_fill: StyleBoxFlat = StyleBoxFlat.new()
	boss_fill.bg_color = Color(0.88, 0.22, 0.20, 1.0)
	boss_fill.corner_radius_top_left = 4
	boss_fill.corner_radius_top_right = 4
	boss_fill.corner_radius_bottom_left = 4
	boss_fill.corner_radius_bottom_right = 4
	boss_hp_bar.add_theme_stylebox_override("fill", boss_fill)

	var shrapnel_fill: StyleBoxFlat = StyleBoxFlat.new()
	shrapnel_fill.bg_color = Color(0.22, 0.714, 1.0, 1.0)
	shrapnel_fill.corner_radius_top_left = 4
	shrapnel_fill.corner_radius_top_right = 4
	shrapnel_fill.corner_radius_bottom_left = 4
	shrapnel_fill.corner_radius_bottom_right = 4
	shrapnel_bar.add_theme_stylebox_override("fill", shrapnel_fill)


func _make_panel_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.corner_radius_top_left = 8
	sb.corner_radius_top_right = 8
	sb.corner_radius_bottom_left = 8
	sb.corner_radius_bottom_right = 8
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	return sb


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
	if shrapnel_cd_ratio >= 0.99 and attached_count > 0:
		shrapnel_label.text = "[LEERTASTE] Salve (Tap) / Nova (Halten)"
	elif attached_count <= 0:
		shrapnel_label.text = "[LEERTASTE] Keine Teile angedockt"
	else:
		shrapnel_label.text = "[LEERTASTE] Runen-Salve laedt..."


func _on_temp_armor_changed(current_armor: float) -> void:
	_temp_armor = current_armor


func _on_wave_started(wave_number: int, wave_title: String, total_enemies: int) -> void:
	wave_label.text = "WELLE %d  —  %s" % [wave_number, wave_title]
	enemies_label.text = "Gegner verbleibend: %d" % total_enemies


func _on_enemy_count_changed(remaining: int) -> void:
	enemies_label.text = "Gegner verbleibend: %d" % remaining


func _on_xp_gained(_amount: int, total_shards: int) -> void:
	_total_shards = total_shards
	shards_label.text = "Runen-Splitter: %d" % total_shards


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
			lines.append("[AKTIV] %s" % (syn["name"] as String))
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
	boss_name_label.text = "%s — %s" % [boss_name, boss_title]
	boss_phase_label.text = "Phase 1 / %d" % phase_count
	boss_hp_bar.max_value = max_hp
	boss_hp_bar.value = max_hp


func _on_boss_hp_changed(current_hp: float, max_hp: float, phase: int, phase_count: int) -> void:
	boss_hp_bar.max_value = max_hp
	boss_hp_bar.value = current_hp
	boss_phase_label.text = "Phase %d / %d  (%d / %d HP)" % [phase, phase_count, int(ceil(current_hp)), int(max_hp)]


func _on_boss_defeated(_boss_name: String) -> void:
	var remaining: Array[Node] = get_tree().get_nodes_in_group("bosses")
	if remaining.is_empty():
		boss_panel.visible = false


func _on_mission_completed(mission_id: int, mission_title: String, reward_text: String) -> void:
	Engine.time_scale = 1.0
	get_tree().paused = true
	SoundManager.set_magnet_hum_active(false)
	boss_panel.visible = false
	victory_stats_label.text = "Mission %d: %s abgeschlossen!\n\nGesammelte Runen-Splitter: %d\nBelohnung: %s" % [mission_id, mission_title, _total_shards, reward_text]
	next_mission_button.visible = MissionManager.has_next_mission()
	victory_overlay.visible = true


func _on_wave_completed(wave_number: int) -> void:
	get_tree().paused = true
	SoundManager.set_magnet_hum_active(false)
	upgrade_subtitle.text = "Welle %d bezwungen! Waehle ein permanentes Run-Upgrade:" % wave_number
	_populate_upgrade_cards()
	upgrade_overlay.visible = true


func _populate_upgrade_cards() -> void:
	for child: Node in upgrade_cards_box.get_children():
		child.queue_free()

	var shuffled: Array[UpgradeData] = _upgrade_pool.duplicate()
	shuffled.shuffle()
	var offer_count: int = mini(3, shuffled.size())

	for i: int in range(offer_count):
		var upg: UpgradeData = shuffled[i]
		var card: PanelContainer = PanelContainer.new()
		card.custom_minimum_size = Vector2(230.0, 210.0)
		card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.14, 0.155, 0.18, 0.96), upg.accent_color))

		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 10)
		card.add_child(vbox)

		var title_lbl: Label = Label.new()
		title_lbl.text = upg.title
		title_lbl.add_theme_font_size_override("font_size", 20)
		title_lbl.add_theme_color_override("font_color", upg.accent_color)
		title_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		vbox.add_child(title_lbl)

		var desc_lbl: Label = Label.new()
		desc_lbl.text = upg.description
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		vbox.add_child(desc_lbl)

		var btn: Button = Button.new()
		btn.text = "Runen-Segen waehlen"
		btn.custom_minimum_size = Vector2(0.0, 38.0)
		btn.pressed.connect(func() -> void:
			_on_upgrade_chosen(upg)
		)
		vbox.add_child(btn)

		upgrade_cards_box.add_child(card)


func _on_upgrade_chosen(upg: UpgradeData) -> void:
	SoundManager.play_sfx("ui_click", -3.0, false)
	upgrade_overlay.visible = false
	get_tree().paused = false
	EventBus.upgrade_selected.emit(upg)


func _on_game_over(wave_reached: int, enemies_killed: int, total_shards: int) -> void:
	Engine.time_scale = 1.0
	get_tree().paused = true
	SoundManager.set_magnet_hum_active(false)
	game_over_stats_label.text = "Erreichte Welle: %d\nBesiegte Gegner: %d\nGesammelte Runen-Splitter: %d" % [wave_reached, enemies_killed, total_shards]
	game_over_overlay.visible = true


func _on_restart_pressed() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	SoundManager.set_magnet_hum_active(false)
	get_tree().reload_current_scene()


func _on_next_mission_pressed() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	SoundManager.set_magnet_hum_active(false)
	MissionManager.advance_to_next_mission()
	get_tree().reload_current_scene()


func _on_return_to_menu_pressed() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	SoundManager.set_magnet_hum_active(false)
	get_tree().change_scene_to_file(MAIN_MENU_PATH)


func _exit_tree() -> void:
	if _toast_tween != null and _toast_tween.is_running():
		_toast_tween.kill()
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
