class_name MainMenu
extends Node3D

## Mittelalterliches Hauptmenue mit Live-3D-Diorama, sanfter Kamera-Bewegung und 10-Missionen-Auswahl.

const ARENA_SCENE_PATH: String = "res://world/MainArena.tscn"

const DIORAMA_PART_PATHS: Array[String] = [
	"res://parts/resources/castle_merlon.tres",
	"res://parts/resources/ballista.tres",
	"res://parts/resources/iron_ram.tres",
	"res://parts/resources/rune_crystal.tres",
	"res://parts/resources/spear_barricade.tres",
	"res://parts/resources/trebuchet.tres"
]

const CAMERA_LOOK_TARGET: Vector3 = Vector3(0.0, 1.1, -0.4)
const CAMERA_BASE_RADIUS: float = 9.2
const CAMERA_BASE_HEIGHT_OFFSET: float = 4.1
const CAMERA_ORBIT_AMPLITUDE: float = 0.22
const CAMERA_ORBIT_SPEED: float = 0.28
const CAMERA_RADIUS_SWAY: float = 0.35
const CAMERA_RADIUS_SPEED: float = 0.21
const CAMERA_BOB_AMPLITUDE: float = 0.18
const CAMERA_BOB_SPEED: float = 0.42

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var sun_light: DirectionalLight3D = $DirectionalLight3D
@onready var menu_camera: Camera3D = $Camera3D
@onready var diorama_pivot: Node3D = $DioramaPivot
@onready var main_panel: PanelContainer = $UI/Center/MainPanel
@onready var mission_panel: PanelContainer = $UI/Center/MissionSelectPanel
@onready var start_current_btn: Button = $UI/Center/MainPanel/VBox/StartCurrentButton
@onready var campaign_btn: Button = $UI/Center/MainPanel/VBox/CampaignButton
@onready var quit_btn: Button = $UI/Center/MainPanel/VBox/QuitButton
@onready var campaign_header_lbl: Label = $UI/Center/MissionSelectPanel/VBox/TopBar/HeaderLabel
@onready var unlock_all_toggle: CheckButton = $UI/Center/MissionSelectPanel/VBox/TopBar/UnlockAllToggle
@onready var back_btn: Button = $UI/Center/MissionSelectPanel/VBox/TopBar/BackButton
@onready var mission_grid: GridContainer = $UI/Center/MissionSelectPanel/VBox/Scroll/MissionGrid

var _diorama_time: float = 0.0
var _is_exiting: bool = false
var _is_transitioning: bool = false
var _fade_curtain: ColorRect = null
var _fade_tween: Tween = null
var _menu_grass_mat: ShaderMaterial = null


func _ready() -> void:
	Engine.time_scale = 1.0
	var tree: SceneTree = get_tree()
	if is_instance_valid(tree):
		tree.paused = false

	if is_instance_valid(world_env) and is_instance_valid(sun_light):
		VisualBuilder.apply_lighting_preset(world_env, sun_light, VisualBuilder.LightingPreset.GOLDEN_HOUR)
	_build_3d_diorama()
	_style_panels()
	_style_menu_buttons()
	_build_fade_curtain()

	if is_instance_valid(mission_panel):
		mission_panel.visible = false
	if is_instance_valid(main_panel):
		main_panel.visible = true

	if is_instance_valid(MissionManager) and is_instance_valid(start_current_btn):
		var cur: MissionData = MissionManager.get_current_mission()
		start_current_btn.text = "Mission %d starten: %s" % [cur.mission_id, cur.title]

	if is_instance_valid(unlock_all_toggle) and is_instance_valid(MissionManager):
		unlock_all_toggle.button_pressed = MissionManager.is_unlock_all_enabled()
		unlock_all_toggle.toggled.connect(_on_unlock_all_toggled)

	if is_instance_valid(start_current_btn):
		start_current_btn.pressed.connect(_on_start_current_pressed)
	if is_instance_valid(campaign_btn):
		campaign_btn.pressed.connect(_on_campaign_pressed)
	if is_instance_valid(quit_btn):
		quit_btn.pressed.connect(_on_quit_pressed)
	if is_instance_valid(back_btn):
		back_btn.pressed.connect(_on_back_pressed)

	_populate_mission_cards()


func _exit_tree() -> void:
	_is_exiting = true
	if _fade_tween != null and is_instance_valid(_fade_tween):
		_fade_tween.kill()
	_menu_grass_mat = null


func _process(delta: float) -> void:
	if _is_exiting:
		return
	if is_instance_valid(diorama_pivot):
		diorama_pivot.rotate_y(delta * 0.42)
	_update_diorama_camera(delta)


func _update_diorama_camera(delta: float) -> void:
	if not is_instance_valid(menu_camera) or not menu_camera.is_inside_tree():
		return
	_diorama_time += delta
	var orbit_angle: float = sin(_diorama_time * CAMERA_ORBIT_SPEED) * CAMERA_ORBIT_AMPLITUDE
	var radius: float = CAMERA_BASE_RADIUS + sin(_diorama_time * CAMERA_RADIUS_SPEED) * CAMERA_RADIUS_SWAY
	var height_y: float = CAMERA_LOOK_TARGET.y + CAMERA_BASE_HEIGHT_OFFSET + sin(_diorama_time * CAMERA_BOB_SPEED) * CAMERA_BOB_AMPLITUDE
	var cam_pos: Vector3 = Vector3(
		CAMERA_LOOK_TARGET.x + sin(orbit_angle) * radius,
		height_y,
		CAMERA_LOOK_TARGET.z + cos(orbit_angle) * radius
	)
	menu_camera.position = cam_pos
	menu_camera.look_at(CAMERA_LOOK_TARGET, Vector3.UP)


func _build_3d_diorama() -> void:
	if not is_instance_valid(diorama_pivot):
		return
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
		var loaded_res: Resource = load(DIORAMA_PART_PATHS[i])
		if not is_instance_valid(loaded_res):
			continue
		var pdata: PartData = loaded_res as PartData
		if not is_instance_valid(pdata):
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

	_build_diorama_meadow_and_banners()


func _build_diorama_meadow_and_banners() -> void:
	var stone_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.WEATHERED_STONE)
	var crimson_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.CRIMSON_CLOTH)
	var blue_mat: StandardMaterial3D = MedievalMaterials.get_material(MedievalMaterials.MatType.BANNER_BLUE)
	for px: float in [-3.8, 3.8]:
		var pillar_holder: Node3D = Node3D.new()
		pillar_holder.position = Vector3(px, 0.0, -4.6)
		add_child(pillar_holder)
		var pillar_mesh: MeshInstance3D = MeshInstance3D.new()
		var pbox: BoxMesh = BoxMesh.new()
		pbox.size = Vector3(0.9, 3.6, 0.9)
		pillar_mesh.mesh = pbox
		pillar_mesh.material_override = stone_mat
		pillar_mesh.position = Vector3(0.0, 1.8, 0.0)
		pillar_holder.add_child(pillar_mesh)
		VisualBuilder._add_pennant_flag(pillar_holder, Vector3(0.0, 3.6, 0.0), 1.6, crimson_mat if px < 0.0 else blue_mat, -1.0 if px < 0.0 else 1.0)

	var grass_sh: Resource = load("res://shaders/stylized_grass.gdshader")
	if is_instance_valid(grass_sh) and grass_sh is Shader:
		_menu_grass_mat = ShaderMaterial.new()
		_menu_grass_mat.shader = grass_sh as Shader
		_menu_grass_mat.set_shader_parameter("base_color", Vector3(0.18, 0.34, 0.14))
		_menu_grass_mat.set_shader_parameter("tip_color", Vector3(0.46, 0.64, 0.25))
		_menu_grass_mat.set_shader_parameter("wind_strength", 0.26)
		var st: SurfaceTool = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for b: int in range(3):
			var ang: float = float(b) * (PI / 3.0)
			var c: float = cos(ang) * 0.10
			var s: float = sin(ang) * 0.10
			st.set_color(Color.WHITE); st.add_vertex(Vector3(-c, 0.0, -s))
			st.set_color(Color.WHITE); st.add_vertex(Vector3(c, 0.0, s))
			st.set_color(Color.WHITE); st.add_vertex(Vector3(0.0, 0.72, 0.0))
		st.generate_normals()
		var mm: MultiMesh = MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = st.commit()
		mm.instance_count = 360
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = 2026
		for i: int in range(360):
			var r: float = rng.randf_range(4.2, 16.5)
			var a: float = rng.randf_range(0.0, TAU)
			var t: Transform3D = Transform3D.IDENTITY.rotated(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * rng.randf_range(0.75, 1.35))
			t.origin = Vector3(cos(a) * r, -0.10, sin(a) * r)
			mm.set_instance_transform(i, t)
		var mmi: MultiMeshInstance3D = MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = _menu_grass_mat
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


func _style_menu_buttons() -> void:
	var gold_accent: Color = Color(0.878, 0.682, 0.235, 0.92)
	var steel_accent: Color = Color(0.38, 0.74, 0.96, 0.92)
	var muted_accent: Color = Color(0.54, 0.58, 0.64, 0.80)
	_apply_btn_theme(start_current_btn, gold_accent)
	_apply_btn_theme(campaign_btn, steel_accent)
	_apply_btn_theme(quit_btn, muted_accent)
	_apply_btn_theme(back_btn, muted_accent)


func _apply_btn_theme(btn: Button, accent: Color) -> void:
	if not is_instance_valid(btn):
		return
	btn.add_theme_stylebox_override("normal", _make_panel_style(Color(0.14, 0.16, 0.20, 0.95), Color(accent.r, accent.g, accent.b, 0.78), 7, 14, 8))
	btn.add_theme_stylebox_override("hover", _make_panel_style(Color(0.20, 0.23, 0.28, 0.98), accent, 7, 14, 8))
	btn.add_theme_stylebox_override("pressed", _make_panel_style(Color(0.09, 0.11, 0.14, 0.98), accent, 7, 14, 8))
	btn.add_theme_color_override("font_color", Color(0.96, 0.95, 0.90, 1.0))
	btn.add_theme_color_override("font_hover_color", Color(1.0, 0.94, 0.68, 1.0))


func _build_fade_curtain() -> void:
	var ui_layer: CanvasLayer = $UI as CanvasLayer
	if not is_instance_valid(ui_layer):
		return
	_fade_curtain = ColorRect.new()
	_fade_curtain.color = Color(0.03, 0.035, 0.045, 0.0)
	_fade_curtain.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_curtain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui_layer.add_child(_fade_curtain)


func _style_panels() -> void:
	var sb: StyleBoxFlat = _make_panel_style(Color(0.09, 0.105, 0.125, 0.90), Color(0.878, 0.682, 0.235, 0.85), 10, 20, 18)
	if is_instance_valid(main_panel):
		main_panel.add_theme_stylebox_override("panel", sb)
	if is_instance_valid(mission_panel):
		mission_panel.add_theme_stylebox_override("panel", sb)


func _make_panel_style(bg: Color, border: Color, corner_radius: int = 10, margin_h: int = 20, margin_v: int = 18) -> StyleBoxFlat:
	var sb: StyleBoxFlat = StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 3
	sb.corner_radius_top_left = corner_radius
	sb.corner_radius_top_right = corner_radius
	sb.corner_radius_bottom_left = corner_radius
	sb.corner_radius_bottom_right = corner_radius
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0.0, 2.0)
	sb.content_margin_left = margin_h
	sb.content_margin_right = margin_h
	sb.content_margin_top = margin_v
	sb.content_margin_bottom = margin_v
	return sb


func _populate_mission_cards() -> void:
	if _is_exiting or not is_instance_valid(mission_grid) or not is_instance_valid(MissionManager):
		return
	for child: Node in mission_grid.get_children():
		if is_instance_valid(child):
			mission_grid.remove_child(child)
			child.queue_free()

	var missions: Array[MissionData] = MissionManager.get_all_missions()
	var completed_count: int = 0
	for m: MissionData in missions:
		if not is_instance_valid(m):
			continue
		if MissionManager.is_mission_completed(m.mission_id):
			completed_count += 1
		var card: PanelContainer = _create_mission_card(m)
		mission_grid.add_child(card)

	if is_instance_valid(campaign_header_lbl):
		campaign_header_lbl.text = "KAMPAGNE — %d SCHAUPLAETZE (%d/%d abgeschlossen)" % [
			missions.size(),
			completed_count,
			missions.size()
		]


func _create_mission_card(m: MissionData) -> PanelContainer:
	var unlocked: bool = MissionManager.is_mission_unlocked(m.mission_id)
	var completed: bool = MissionManager.is_mission_completed(m.mission_id)

	var accent_col: Color = Color(0.32, 0.84, 0.48, 0.95) if completed else (Color(0.28, 0.76, 1.0, 0.95) if unlocked else Color(0.45, 0.48, 0.54, 0.72))
	var card_bg: Color = Color(0.115, 0.135, 0.165, 0.96) if unlocked else Color(0.095, 0.105, 0.125, 0.90)
	var badge_bg: Color = Color(0.14, 0.30, 0.19, 0.95) if completed else (Color(0.12, 0.25, 0.36, 0.95) if unlocked else Color(0.18, 0.19, 0.22, 0.90))
	var status_text: String = "ABGESCHLOSSEN" if completed else ("BEREIT" if unlocked else "GESPERRT")

	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(420.0, 176.0)
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _make_panel_style(card_bg, accent_col, 8, 14, 12))

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vbox.add_theme_constant_override("separation", 6)
	card.add_child(vbox)

	var header_row: HBoxContainer = HBoxContainer.new()
	header_row.add_theme_constant_override("separation", 8)
	vbox.add_child(header_row)

	var title_lbl: Label = Label.new()
	title_lbl.text = "%02d. %s" % [m.mission_id, m.title]
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title_lbl.add_theme_font_size_override("font_size", 16)
	title_lbl.add_theme_color_override("font_color", Color(0.95, 0.96, 0.98, 1.0) if unlocked else Color(0.66, 0.69, 0.74, 0.9))
	header_row.add_child(title_lbl)

	var badge_panel: PanelContainer = PanelContainer.new()
	badge_panel.add_theme_stylebox_override("panel", _make_panel_style(badge_bg, accent_col, 6, 8, 3))
	header_row.add_child(badge_panel)

	var badge_lbl: Label = Label.new()
	badge_lbl.text = status_text
	badge_lbl.add_theme_font_size_override("font_size", 11)
	badge_lbl.add_theme_color_override("font_color", accent_col)
	badge_panel.add_child(badge_lbl)

	var biome_enemy_lbl: Label = Label.new()
	biome_enemy_lbl.text = "Biom: %s (%d Wellen)  •  Gegner: %s" % [
		MissionManager.get_biome_label(m.biome_type),
		m.wave_count,
		_format_enemy_hint(m)
	]
	biome_enemy_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	biome_enemy_lbl.add_theme_font_size_override("font_size", 12)
	biome_enemy_lbl.add_theme_color_override("font_color", Color(0.80, 0.87, 0.94, 0.95))
	vbox.add_child(biome_enemy_lbl)

	var boss_lbl: Label = Label.new()
	boss_lbl.text = "Boss-Teaser: %s" % m.boss_display_name
	boss_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	boss_lbl.add_theme_font_size_override("font_size", 12)
	boss_lbl.add_theme_color_override("font_color", Color(0.95, 0.74, 0.32, 0.98))
	vbox.add_child(boss_lbl)

	var reward_lbl: Label = Label.new()
	reward_lbl.text = "Belohnung: %s" % m.reward_description
	reward_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	reward_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	reward_lbl.add_theme_font_size_override("font_size", 12)
	reward_lbl.add_theme_color_override("font_color", Color(0.72, 0.80, 0.88, 0.92))
	vbox.add_child(reward_lbl)

	var btn: Button = Button.new()
	btn.custom_minimum_size = Vector2(0.0, 34.0)
	btn.text = "Mission %d starten" % m.mission_id if unlocked else "Gesperrt (Mission %d noetig)" % maxi(m.mission_id - 1, 1)
	btn.disabled = not unlocked
	_apply_btn_theme(btn, accent_col)
	btn.pressed.connect(_on_mission_card_pressed.bind(m.mission_id))
	vbox.add_child(btn)

	return card


func _format_enemy_hint(m: MissionData) -> String:
	var types: Array[String] = ["Soldaten"]
	if m.archer_weight > 0.0:
		types.append("Schuetzen")
	if m.lancer_weight > 0.0:
		types.append("Lanzen")
	if m.catapult_weight > 0.0:
		types.append("Katapulte")
	return ", ".join(types)


func _play_ui_click() -> void:
	if not _is_exiting and is_instance_valid(SoundManager):
		SoundManager.play_sfx("ui_click", -3.0, false)


func _launch_mission(mission_id: int) -> void:
	if _is_exiting or _is_transitioning:
		return
	_is_transitioning = true
	_play_ui_click()
	if is_instance_valid(MissionManager):
		MissionManager.select_mission(mission_id)
	if is_instance_valid(_fade_curtain) and DisplayServer.get_name() != "headless":
		if _fade_tween != null and is_instance_valid(_fade_tween):
			_fade_tween.kill()
		_fade_tween = create_tween()
		_fade_tween.tween_property(_fade_curtain, "color:a", 1.0, 0.22)
		_fade_tween.tween_callback(func() -> void:
			var tree: SceneTree = get_tree()
			if is_instance_valid(tree):
				tree.change_scene_to_file(ARENA_SCENE_PATH)
		)
	else:
		var tree: SceneTree = get_tree()
		if is_instance_valid(tree):
			tree.change_scene_to_file(ARENA_SCENE_PATH)


func _on_mission_card_pressed(mission_id: int) -> void:
	_launch_mission(mission_id)


func _on_start_current_pressed() -> void:
	if _is_exiting or not is_instance_valid(MissionManager):
		return
	_launch_mission(MissionManager.get_current_mission_id())


func _on_campaign_pressed() -> void:
	if _is_exiting:
		return
	_play_ui_click()
	if is_instance_valid(main_panel):
		main_panel.visible = false
	if is_instance_valid(mission_panel):
		mission_panel.visible = true
	_populate_mission_cards()


func _on_back_pressed() -> void:
	if _is_exiting:
		return
	_play_ui_click()
	if is_instance_valid(mission_panel):
		mission_panel.visible = false
	if is_instance_valid(main_panel):
		main_panel.visible = true


func _on_unlock_all_toggled(toggled_on: bool) -> void:
	if _is_exiting:
		return
	_play_ui_click()
	if is_instance_valid(MissionManager):
		MissionManager.set_unlock_all(toggled_on)
	_populate_mission_cards()


func _on_quit_pressed() -> void:
	if _is_exiting or _is_transitioning:
		return
	_is_transitioning = true
	_play_ui_click()
	var tree: SceneTree = get_tree()
	if is_instance_valid(tree):
		tree.quit()
