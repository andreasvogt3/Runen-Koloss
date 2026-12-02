class_name MainMenu
extends Node3D

## Mittelalterliches Hauptmenue mit Live-3D-Diorama und 10-Missionen-Auswahl.

const ARENA_SCENE_PATH: String = "res://world/MainArena.tscn"

const DIORAMA_PART_PATHS: Array[String] = [
	"res://parts/resources/castle_merlon.tres",
	"res://parts/resources/ballista.tres",
	"res://parts/resources/iron_ram.tres",
	"res://parts/resources/rune_crystal.tres",
	"res://parts/resources/spear_barricade.tres",
	"res://parts/resources/trebuchet.tres"
]

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun_light: DirectionalLight3D = $DirectionalLight3D
@onready var diorama_pivot: Node3D = $DioramaPivot
@onready var main_panel: PanelContainer = $UI/Center/MainPanel
@onready var mission_panel: PanelContainer = $UI/Center/MissionSelectPanel
@onready var start_current_btn: Button = $UI/Center/MainPanel/VBox/StartCurrentButton
@onready var campaign_btn: Button = $UI/Center/MainPanel/VBox/CampaignButton
@onready var quit_btn: Button = $UI/Center/MainPanel/VBox/QuitButton
@onready var unlock_all_toggle: CheckButton = $UI/Center/MissionSelectPanel/VBox/TopBar/UnlockAllToggle
@onready var back_btn: Button = $UI/Center/MissionSelectPanel/VBox/TopBar/BackButton
@onready var mission_grid: GridContainer = $UI/Center/MissionSelectPanel/VBox/Scroll/MissionGrid


func _ready() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	VisualBuilder.apply_lighting_preset(world_env, sun_light, VisualBuilder.LightingPreset.GOLDEN_HOUR)
	_build_3d_diorama()
	_style_panels()

	mission_panel.visible = false
	main_panel.visible = true

	var cur: MissionData = MissionManager.get_current_mission()
	start_current_btn.text = "Mission %d starten: %s" % [cur.mission_id, cur.title]

	unlock_all_toggle.button_pressed = MissionManager.is_unlock_all_enabled()
	unlock_all_toggle.toggled.connect(_on_unlock_all_toggled)
	start_current_btn.pressed.connect(_on_start_current_pressed)
	campaign_btn.pressed.connect(_on_campaign_pressed)
	quit_btn.pressed.connect(_on_quit_pressed)
	back_btn.pressed.connect(_on_back_pressed)

	_populate_mission_cards()


func _process(delta: float) -> void:
	if diorama_pivot != null:
		diorama_pivot.rotate_y(delta * 0.42)


func _build_3d_diorama() -> void:
	var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.COBBLESTONE)
	var floor_mesh: MeshInstance3D = MeshInstance3D.new()
	var floor_box: BoxMesh = BoxMesh.new()
	floor_box.size = Vector3(36.0, 0.5, 36.0)
	floor_mesh.mesh = floor_box
	floor_mesh.material_override = MedievalMaterials.get_material(MedievalMaterials.MatType.MOSS_GROUND)
	floor_mesh.position = Vector3(0.0, -0.35, 0.0)
	add_child(floor_mesh)

	var dais: MeshInstance3D = MeshInstance3D.new()
	var dais_cyl: CylinderMesh = CylinderMesh.new()
	dais_cyl.top_radius = 3.2
	dais_cyl.bottom_radius = 3.7
	dais_cyl.height = 0.55
	dais.mesh = dais_cyl
	dais.material_override = stone_mat
	dais.position = Vector3(0.0, 0.15, 0.0)
	add_child(dais)

	var core_holder: Node3D = Node3D.new()
	core_holder.position = Vector3(0.0, 1.25, 0.0)
	diorama_pivot.add_child(core_holder)
	VisualBuilder.build_core_visual(core_holder)

	for i: int in range(DIORAMA_PART_PATHS.size()):
		var pdata: PartData = load(DIORAMA_PART_PATHS[i]) as PartData
		if pdata == null:
			continue
		var angle: float = (float(i) / float(DIORAMA_PART_PATHS.size())) * TAU
		var holder: Node3D = Node3D.new()
		holder.position = Vector3(sin(angle) * 1.95, 1.25, cos(angle) * 1.95)
		holder.rotation.y = angle
		diorama_pivot.add_child(holder)
		VisualBuilder.build_part_visual(holder, pdata)

	for sx: float in [-4.5, 4.5]:
		var torch: Node3D = Node3D.new()
		torch.position = Vector3(sx, 0.0, -1.5)
		add_child(torch)
		VisualBuilder.build_torch_post(torch, true)

	var house_l: Node3D = Node3D.new()
	house_l.position = Vector3(-7.5, 0.0, -5.5)
	house_l.rotation_degrees.y = 25.0
	add_child(house_l)
	VisualBuilder.build_half_timber_house(house_l, true, 1.1)

	var mill_r: Node3D = Node3D.new()
	mill_r.position = Vector3(7.5, 0.0, -6.0)
	mill_r.rotation_degrees.y = -25.0
	add_child(mill_r)
	VisualBuilder.build_windmill(mill_r)


func _style_panels() -> void:
	var sb: StyleBoxFlat = _make_panel_style(Color(0.09, 0.105, 0.125, 0.90), Color(0.878, 0.682, 0.235, 0.85))
	main_panel.add_theme_stylebox_override("panel", sb)
	mission_panel.add_theme_stylebox_override("panel", sb)


func _make_panel_style(bg: Color, border: Color) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_left = 10
	sb.corner_radius_bottom_right = 10
	sb.content_margin_left = 20
	sb.content_margin_right = 20
	sb.content_margin_top = 18
	sb.content_margin_bottom = 18
	return sb


func _populate_mission_cards() -> void:
	for child: Node in mission_grid.get_children():
		child.queue_free()

	for m: MissionData in MissionManager.get_all_missions():
		var unlocked: bool = MissionManager.is_mission_unlocked(m.mission_id)
		var completed: bool = MissionManager.is_mission_completed(m.mission_id)

		var border_col: Color = Color(0.32, 0.78, 0.42, 0.9) if completed else (Color(0.22, 0.714, 1.0, 0.9) if unlocked else Color(0.35, 0.37, 0.4, 0.65))
		var card: PanelContainer = PanelContainer.new()
		card.custom_minimum_size = Vector2(360.0, 126.0)
		card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.12, 0.135, 0.16, 0.95), border_col))

		var vbox: VBoxContainer = VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 5)
		card.add_child(vbox)

		var status_tag: String = "[ABGESCHLOSSEN]" if completed else ("[FREIGESCHALTET]" if unlocked else "[GESPERRT]")
		var header_lbl: Label = Label.new()
		header_lbl.text = "%d. %s   %s" % [m.mission_id, m.title, status_tag]
		header_lbl.add_theme_font_size_override("font_size", 15)
		header_lbl.add_theme_color_override("font_color", border_col)
		vbox.add_child(header_lbl)

		var info_lbl: Label = Label.new()
		info_lbl.text = "Biom: %s  |  Wellen: %d  |  Boss: %s" % [MissionManager.get_biome_label(m.biome_type), m.wave_count, m.boss_display_name]
		info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		info_lbl.add_theme_font_size_override("font_size", 13)
		vbox.add_child(info_lbl)

		var btn: Button = Button.new()
		btn.text = "Mission %d starten" % m.mission_id if unlocked else "Noch gesperrt"
		btn.disabled = not unlocked
		var mid: int = m.mission_id
		btn.pressed.connect(func() -> void:
			_launch_mission(mid)
		)
		vbox.add_child(btn)

		mission_grid.add_child(card)


func _launch_mission(mission_id: int) -> void:
	SoundManager.play_sfx("ui_click", -3.0, false)
	MissionManager.select_mission(mission_id)
	get_tree().change_scene_to_file(ARENA_SCENE_PATH)


func _on_start_current_pressed() -> void:
	_launch_mission(MissionManager.get_current_mission_id())


func _on_campaign_pressed() -> void:
	SoundManager.play_sfx("ui_click", -3.0, false)
	main_panel.visible = false
	mission_panel.visible = true
	_populate_mission_cards()


func _on_back_pressed() -> void:
	SoundManager.play_sfx("ui_click", -3.0, false)
	mission_panel.visible = false
	main_panel.visible = true


func _on_unlock_all_toggled(toggled_on: bool) -> void:
	SoundManager.play_sfx("ui_click", -3.0, false)
	MissionManager.set_unlock_all(toggled_on)
	_populate_mission_cards()


func _on_quit_pressed() -> void:
	get_tree().quit()
