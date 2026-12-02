class_name HUD
extends CanvasLayer

## Minimalistisches HUD im Thronefall-Stil inkl. Upgrade-Auswahl und Game-Over-Screen.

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

@onready var shards_label: Label = $RootControl/TopRightPanel/VBox/ShardsLabel
@onready var synergies_label: Label = $RootControl/TopRightPanel/VBox/SynergiesLabel

@onready var upgrade_overlay: ColorRect = $RootControl/UpgradeOverlay
@onready var upgrade_subtitle: Label = $RootControl/UpgradeOverlay/Center/Panel/VBox/SubtitleLabel
@onready var upgrade_cards_box: HBoxContainer = $RootControl/UpgradeOverlay/Center/Panel/VBox/CardsBox

@onready var game_over_overlay: ColorRect = $RootControl/GameOverOverlay
@onready var game_over_stats_label: Label = $RootControl/GameOverOverlay/Center/Panel/VBox/StatsLabel
@onready var restart_button: Button = $RootControl/GameOverOverlay/Center/Panel/VBox/RestartButton

var _upgrade_pool: Array[UpgradeData] = []
var _toast_tween: Tween = null
var _temp_armor: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	upgrade_overlay.visible = false
	game_over_overlay.visible = false
	toast_label.modulate.a = 0.0

	for path: String in UPGRADE_PATHS:
		var upg: UpgradeData = load(path) as UpgradeData
		if upg != null:
			_upgrade_pool.append(upg)

	_apply_medieval_styles()

	EventBus.core_stats_changed.connect(_on_core_stats_changed)
	EventBus.temp_armor_changed.connect(_on_temp_armor_changed)
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.enemy_count_changed.connect(_on_enemy_count_changed)
	EventBus.xp_gained.connect(_on_xp_gained)
	EventBus.synergies_updated.connect(_on_synergies_updated)
	EventBus.synergy_activated.connect(_on_synergy_activated)
	EventBus.wave_completed.connect(_on_wave_completed)
	EventBus.game_over.connect(_on_game_over)
	restart_button.pressed.connect(_on_restart_pressed)


func _apply_medieval_styles() -> void:
	var panel_style: StyleBoxFlat = _make_panel_style(Color(0.11, 0.125, 0.145, 0.88), Color(0.878, 0.682, 0.235, 0.75))
	stats_panel.add_theme_stylebox_override("panel", panel_style)
	wave_panel.add_theme_stylebox_override("panel", panel_style)
	synergy_panel.add_theme_stylebox_override("panel", panel_style)
	controls_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.1, 0.12, 0.78), Color(0.45, 0.5, 0.55, 0.55)))

	var hp_fill: StyleBoxFlat = StyleBoxFlat.new()
	hp_fill.bg_color = Color(0.76, 0.24, 0.24, 1.0)
	hp_fill.corner_radius_top_left = 4
	hp_fill.corner_radius_top_right = 4
	hp_fill.corner_radius_bottom_left = 4
	hp_fill.corner_radius_bottom_right = 4
	hp_bar.add_theme_stylebox_override("fill", hp_fill)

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
		shrapnel_label.text = "[LEERTASTE] Runen-Ausstoss BEREIT"
	elif attached_count <= 0:
		shrapnel_label.text = "[LEERTASTE] Keine Teile angedockt"
	else:
		shrapnel_label.text = "[LEERTASTE] Laedt..."


func _on_temp_armor_changed(current_armor: float) -> void:
	_temp_armor = current_armor


func _on_wave_started(wave_number: int, wave_title: String, total_enemies: int) -> void:
	wave_label.text = "WELLE %d  —  %s" % [wave_number, wave_title]
	enemies_label.text = "Gegner verbleibend: %d" % total_enemies


func _on_enemy_count_changed(remaining: int) -> void:
	enemies_label.text = "Gegner verbleibend: %d" % remaining


func _on_xp_gained(_amount: int, total_shards: int) -> void:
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
	toast_label.text = "SYNERGIE: %s\n%s" % [display_name, description]
	if _toast_tween != null and _toast_tween.is_running():
		_toast_tween.kill()
	toast_label.modulate.a = 1.0
	_toast_tween = create_tween()
	_toast_tween.tween_interval(2.4)
	_toast_tween.tween_property(toast_label, "modulate:a", 0.0, 0.7)


func _on_wave_completed(wave_number: int) -> void:
	get_tree().paused = true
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
	upgrade_overlay.visible = false
	get_tree().paused = false
	EventBus.upgrade_selected.emit(upg)


func _on_game_over(wave_reached: int, enemies_killed: int, total_shards: int) -> void:
	Engine.time_scale = 1.0
	get_tree().paused = true
	game_over_stats_label.text = "Erreichte Welle: %d\nBesiegte Gegner: %d\nGesammelte Runen-Splitter: %d" % [wave_reached, enemies_killed, total_shards]
	game_over_overlay.visible = true


func _on_restart_pressed() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().reload_current_scene()
