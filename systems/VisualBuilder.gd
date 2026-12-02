class_name VisualBuilder
extends RefCounted

## Prozeduraler Low-Poly-Generator fuer Kern, Bauteile, Gegner, Lager und VFX.

const COL_MOSS: Color = Color(0.329, 0.451, 0.278, 1.0)
const COL_OAK: Color = Color(0.486, 0.325, 0.2, 1.0)
const COL_OAK_DARK: Color = Color(0.353, 0.231, 0.133, 1.0)
const COL_GRANITE: Color = Color(0.482, 0.506, 0.533, 1.0)
const COL_GRANITE_DARK: Color = Color(0.349, 0.373, 0.4, 1.0)
const COL_GOLD: Color = Color(0.878, 0.682, 0.235, 1.0)
const COL_RUNE_BLUE: Color = Color(0.22, 0.714, 1.0, 1.0)
const COL_FIRE_ORANGE: Color = Color(1.0, 0.42, 0.169, 1.0)
const COL_IRON: Color = Color(0.263, 0.286, 0.322, 1.0)
const COL_CRIMSON: Color = Color(0.722, 0.231, 0.231, 1.0)
const COL_TENT_CREAM: Color = Color(0.85, 0.8, 0.69, 1.0)

static var _flash_mat: StandardMaterial3D = null


static func make_material(
	color: Color,
	emission_strength: float = 0.0,
	metallic: float = 0.0,
	roughness: float = 0.78,
	alpha: float = 1.0
) -> StandardMaterial3D:
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	mat.metallic = metallic
	mat.roughness = roughness
	if emission_strength > 0.0:
		mat.emission_enabled = true
		mat.emission = color
		mat.emission_energy_multiplier = emission_strength
	if alpha < 0.99:
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return mat


static func get_flash_material() -> StandardMaterial3D:
	if _flash_mat == null:
		_flash_mat = StandardMaterial3D.new()
		_flash_mat.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
		_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_flash_mat.emission_enabled = true
		_flash_mat.emission = Color(1.0, 1.0, 1.0, 1.0)
		_flash_mat.emission_energy_multiplier = 1.6
	return _flash_mat


static func _add_mesh(
	parent: Node3D,
	mesh: Mesh,
	mat: StandardMaterial3D,
	pos: Vector3 = Vector3.ZERO,
	rot_deg: Vector3 = Vector3.ZERO,
	scale_vec: Vector3 = Vector3.ONE,
	node_name: String = ""
) -> MeshInstance3D:
	var mi: MeshInstance3D = MeshInstance3D.new()
	if not node_name.is_empty():
		mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = scale_vec
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi


static func _box(size: Vector3) -> BoxMesh:
	var m: BoxMesh = BoxMesh.new()
	m.size = size
	return m


static func _cyl(top_r: float, bottom_r: float, height: float, radial_segs: int = 8) -> CylinderMesh:
	var m: CylinderMesh = CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bottom_r
	m.height = height
	m.radial_segments = radial_segs
	return m


static func _sphere(radius: float, radial_segs: int = 12, rings: int = 8) -> SphereMesh:
	var m: SphereMesh = SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = radial_segs
	m.rings = rings
	return m


static func _prism(size: Vector3) -> PrismMesh:
	var m: PrismMesh = PrismMesh.new()
	m.size = size
	return m


static func build_core_visual(parent: Node3D) -> void:
	var granite_mat: StandardMaterial3D = make_material(COL_GRANITE_DARK, 0.0, 0.15, 0.72)
	var gold_mat: StandardMaterial3D = make_material(COL_GOLD, 0.15, 0.65, 0.38)
	var rune_mat: StandardMaterial3D = make_material(COL_RUNE_BLUE, 2.2, 0.1, 0.25)

	_add_mesh(parent, _sphere(0.76, 14, 8), granite_mat, Vector3.ZERO, Vector3.ZERO, Vector3.ONE, "CoreBody")
	_add_mesh(parent, _cyl(0.81, 0.81, 0.16, 12), gold_mat, Vector3.ZERO, Vector3(0.0, 0.0, 0.0))
	_add_mesh(parent, _cyl(0.81, 0.81, 0.16, 12), gold_mat, Vector3.ZERO, Vector3(90.0, 0.0, 0.0))
	_add_mesh(parent, _cyl(0.81, 0.81, 0.16, 12), gold_mat, Vector3.ZERO, Vector3(0.0, 0.0, 90.0))

	var stud_offsets: Array[Vector3] = [
		Vector3(0.0, 0.76, 0.0),
		Vector3(0.0, -0.76, 0.0),
		Vector3(0.76, 0.0, 0.0),
		Vector3(-0.76, 0.0, 0.0),
		Vector3(0.0, 0.0, 0.76),
		Vector3(0.0, 0.0, -0.76)
	]
	for offset: Vector3 in stud_offsets:
		_add_mesh(parent, _box(Vector3(0.22, 0.22, 0.22)), rune_mat, offset, Vector3(45.0, 45.0, 0.0))


static func build_magnet_aura(parent: Node3D) -> MeshInstance3D:
	var aura_mat: StandardMaterial3D = make_material(COL_RUNE_BLUE, 1.4, 0.0, 0.5, 0.22)
	var mesh: CylinderMesh = _cyl(1.0, 1.0, 0.06, 28)
	var mi: MeshInstance3D = _add_mesh(parent, mesh, aura_mat, Vector3(0.0, -0.45, 0.0), Vector3.ZERO, Vector3.ONE, "AuraDisc")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func build_part_visual(parent: Node3D, data: PartData) -> Node3D:
	var main_mat: StandardMaterial3D = make_material(data.color, 0.0, 0.05, 0.8)
	var accent_mat: StandardMaterial3D = make_material(data.accent_color, 0.0, 0.35, 0.55)
	var iron_mat: StandardMaterial3D = make_material(COL_IRON, 0.0, 0.5, 0.45)
	var gold_mat: StandardMaterial3D = make_material(COL_GOLD, 0.15, 0.65, 0.35)
	var rune_mat: StandardMaterial3D = make_material(COL_RUNE_BLUE, 1.8, 0.1, 0.3)

	match data.mesh_type:
		PartData.MeshType.PALISADE:
			for x_off: float in [-0.28, 0.0, 0.28]:
				_add_mesh(parent, _cyl(0.11, 0.13, 0.85, 7), main_mat, Vector3(x_off, 0.0, 0.0))
				_add_mesh(parent, _prism(Vector3(0.22, 0.26, 0.22)), main_mat, Vector3(x_off, 0.55, 0.0))
			_add_mesh(parent, _box(Vector3(0.86, 0.14, 0.18)), accent_mat, Vector3(0.0, -0.1, 0.06))
			return parent

		PartData.MeshType.WOOD_SHIELD:
			_add_mesh(parent, _box(Vector3(0.92, 0.96, 0.16)), main_mat, Vector3(0.0, 0.05, 0.0))
			_add_mesh(parent, _box(Vector3(0.98, 0.12, 0.2)), iron_mat, Vector3(0.0, 0.48, 0.0))
			_add_mesh(parent, _box(Vector3(0.98, 0.12, 0.2)), iron_mat, Vector3(0.0, -0.38, 0.0))
			_add_mesh(parent, _sphere(0.18, 8, 6), gold_mat, Vector3(0.0, 0.05, 0.1))
			return parent

		PartData.MeshType.CASTLE_MERLON:
			_add_mesh(parent, _box(Vector3(0.95, 0.72, 0.65)), main_mat, Vector3(0.0, -0.05, 0.0))
			_add_mesh(parent, _box(Vector3(0.32, 0.34, 0.68)), accent_mat, Vector3(-0.31, 0.46, 0.0))
			_add_mesh(parent, _box(Vector3(0.32, 0.34, 0.68)), accent_mat, Vector3(0.31, 0.46, 0.0))
			_add_mesh(parent, _box(Vector3(0.22, 0.18, 0.7)), rune_mat, Vector3(0.0, -0.05, 0.0))
			return parent

		PartData.MeshType.MILLSTONE:
			_add_mesh(parent, _cyl(0.56, 0.56, 0.36, 12), main_mat, Vector3.ZERO, Vector3(90.0, 0.0, 0.0))
			_add_mesh(parent, _cyl(0.6, 0.6, 0.14, 12), iron_mat, Vector3.ZERO, Vector3(90.0, 0.0, 0.0))
			_add_mesh(parent, _cyl(0.16, 0.16, 0.42, 8), accent_mat, Vector3.ZERO, Vector3(90.0, 0.0, 0.0))
			return parent

		PartData.MeshType.BALLISTA:
			_add_mesh(parent, _cyl(0.46, 0.52, 0.22, 8), main_mat, Vector3(0.0, -0.28, 0.0))
			var pivot: Node3D = Node3D.new()
			pivot.name = "TurretPivot"
			pivot.position = Vector3(0.0, 0.02, 0.0)
			parent.add_child(pivot)
			_add_mesh(pivot, _box(Vector3(0.2, 0.16, 0.95)), main_mat, Vector3(0.0, 0.0, 0.1))
			_add_mesh(pivot, _box(Vector3(0.98, 0.1, 0.14)), accent_mat, Vector3(0.0, 0.04, 0.42))
			_add_mesh(pivot, _box(Vector3(0.08, 0.08, 0.95)), iron_mat, Vector3(0.0, 0.1, 0.25))
			return pivot

		PartData.MeshType.CATAPULT:
			_add_mesh(parent, _box(Vector3(0.84, 0.22, 0.88)), main_mat, Vector3(0.0, -0.25, 0.0))
			var pivot_cat: Node3D = Node3D.new()
			pivot_cat.name = "TurretPivot"
			pivot_cat.position = Vector3(0.0, 0.0, 0.0)
			parent.add_child(pivot_cat)
			_add_mesh(pivot_cat, _box(Vector3(0.12, 0.48, 0.16)), accent_mat, Vector3(-0.28, 0.05, 0.0))
			_add_mesh(pivot_cat, _box(Vector3(0.12, 0.48, 0.16)), accent_mat, Vector3(0.28, 0.05, 0.0))
			_add_mesh(pivot_cat, _box(Vector3(0.14, 0.12, 0.88)), main_mat, Vector3(0.0, 0.2, -0.15), Vector3(32.0, 0.0, 0.0))
			_add_mesh(pivot_cat, _cyl(0.22, 0.16, 0.18, 8), iron_mat, Vector3(0.0, 0.42, -0.45))
			return pivot_cat

		PartData.MeshType.SPEAR_BARRICADE:
			_add_mesh(parent, _box(Vector3(0.85, 0.34, 0.48)), main_mat, Vector3(0.0, -0.18, -0.08))
			for x_pos: float in [-0.26, 0.0, 0.26]:
				_add_mesh(parent, _cyl(0.05, 0.06, 0.95, 6), main_mat, Vector3(x_pos, 0.08, 0.25), Vector3(72.0, 0.0, 0.0))
				_add_mesh(parent, _prism(Vector3(0.14, 0.28, 0.14)), iron_mat, Vector3(x_pos, 0.25, 0.72), Vector3(72.0, 0.0, 0.0))
			return parent

		PartData.MeshType.PITCH_CAULDRON:
			var pitch_mat: StandardMaterial3D = make_material(COL_FIRE_ORANGE, 1.5, 0.0, 0.35)
			_add_mesh(parent, _cyl(0.45, 0.32, 0.56, 10), iron_mat, Vector3(0.0, -0.05, 0.0))
			_add_mesh(parent, _cyl(0.5, 0.5, 0.12, 10), accent_mat, Vector3(0.0, 0.2, 0.0))
			_add_mesh(parent, _cyl(0.4, 0.4, 0.12, 10), pitch_mat, Vector3(0.0, 0.22, 0.0))
			return parent

		PartData.MeshType.TREBUCHET:
			_add_mesh(parent, _box(Vector3(1.05, 0.26, 1.05)), main_mat, Vector3(0.0, -0.32, 0.0))
			var pivot_treb: Node3D = Node3D.new()
			pivot_treb.name = "TurretPivot"
			pivot_treb.position = Vector3(0.0, 0.0, 0.0)
			parent.add_child(pivot_treb)
			_add_mesh(pivot_treb, _box(Vector3(0.16, 1.05, 0.24)), main_mat, Vector3(-0.34, 0.25, 0.0), Vector3(0.0, 0.0, -10.0))
			_add_mesh(pivot_treb, _box(Vector3(0.16, 1.05, 0.24)), main_mat, Vector3(0.34, 0.25, 0.0), Vector3(0.0, 0.0, 10.0))
			_add_mesh(pivot_treb, _box(Vector3(0.18, 0.16, 1.35)), gold_mat, Vector3(0.0, 0.76, 0.05), Vector3(-18.0, 0.0, 0.0))
			_add_mesh(pivot_treb, _box(Vector3(0.38, 0.36, 0.36)), iron_mat, Vector3(0.0, 0.48, 0.52))
			var orb_mat: StandardMaterial3D = make_material(COL_FIRE_ORANGE, 1.8, 0.0, 0.4)
			_add_mesh(pivot_treb, _sphere(0.24, 8, 6), orb_mat, Vector3(0.0, 0.92, -0.45))
			return pivot_treb

	return parent


static func build_enemy_visual(parent: Node3D, data: EnemyData) -> void:
	var primary_mat: StandardMaterial3D = make_material(data.primary_color, 0.0, 0.08, 0.76)
	var secondary_mat: StandardMaterial3D = make_material(data.secondary_color, 0.0, 0.35, 0.52)
	var oak_mat: StandardMaterial3D = make_material(COL_OAK, 0.0, 0.0, 0.8)
	var skin_mat: StandardMaterial3D = make_material(Color(0.88, 0.73, 0.6, 1.0), 0.0, 0.0, 0.75)

	match data.enemy_type:
		EnemyData.EnemyType.FOOTMAN:
			_add_mesh(parent, _cyl(0.28, 0.36, 0.85, 8), primary_mat, Vector3(0.0, 0.45, 0.0))
			_add_mesh(parent, _sphere(0.24, 8, 6), secondary_mat, Vector3(0.0, 1.05, 0.0))
			_add_mesh(parent, _box(Vector3(0.1, 0.65, 0.1)), secondary_mat, Vector3(0.36, 0.72, 0.28), Vector3(38.0, 0.0, 0.0))
			_add_mesh(parent, _box(Vector3(0.12, 0.52, 0.42)), oak_mat, Vector3(-0.36, 0.58, 0.16))

		EnemyData.EnemyType.ARCHER:
			var hood_mat: StandardMaterial3D = make_material(COL_MOSS, 0.0, 0.0, 0.8)
			_add_mesh(parent, _cyl(0.24, 0.32, 0.82, 8), hood_mat, Vector3(0.0, 0.42, 0.0))
			_add_mesh(parent, _sphere(0.21, 8, 6), skin_mat, Vector3(0.0, 0.98, 0.0))
			_add_mesh(parent, _prism(Vector3(0.46, 0.34, 0.46)), primary_mat, Vector3(0.0, 1.18, 0.0))
			_add_mesh(parent, _box(Vector3(0.08, 0.76, 0.12)), oak_mat, Vector3(0.28, 0.68, 0.32))

		EnemyData.EnemyType.LANCER:
			var horse_mat: StandardMaterial3D = make_material(COL_OAK_DARK, 0.0, 0.05, 0.78)
			_add_mesh(parent, _box(Vector3(0.62, 0.58, 1.28)), horse_mat, Vector3(0.0, 0.56, 0.0))
			_add_mesh(parent, _box(Vector3(0.34, 0.55, 0.42)), horse_mat, Vector3(0.0, 0.95, 0.52), Vector3(-25.0, 0.0, 0.0))
			_add_mesh(parent, _cyl(0.26, 0.3, 0.74, 8), primary_mat, Vector3(0.0, 1.15, -0.05))
			_add_mesh(parent, _sphere(0.22, 8, 6), secondary_mat, Vector3(0.0, 1.68, -0.05))
			_add_mesh(parent, _cyl(0.05, 0.08, 2.0, 6), secondary_mat, Vector3(0.38, 1.05, 0.65), Vector3(84.0, 0.0, 0.0))

		EnemyData.EnemyType.SIEGE_CATAPULT:
			_add_mesh(parent, _box(Vector3(1.5, 0.35, 1.85)), oak_mat, Vector3(0.0, 0.42, 0.0))
			for wx: float in [-0.82, 0.82]:
				for wz: float in [-0.62, 0.62]:
					_add_mesh(parent, _cyl(0.34, 0.34, 0.18, 10), secondary_mat, Vector3(wx, 0.34, wz), Vector3(0.0, 0.0, 90.0))
			_add_mesh(parent, _box(Vector3(0.18, 0.9, 0.26)), oak_mat, Vector3(-0.5, 0.88, 0.1))
			_add_mesh(parent, _box(Vector3(0.18, 0.9, 0.26)), oak_mat, Vector3(0.5, 0.88, 0.1))
			_add_mesh(parent, _box(Vector3(0.2, 0.16, 1.65)), primary_mat, Vector3(0.0, 1.05, -0.15), Vector3(28.0, 0.0, 0.0))
			_add_mesh(parent, _sphere(0.32, 8, 6), make_material(COL_GRANITE), Vector3(0.0, 1.45, -0.75))


static func build_camp_visual(parent: Node3D) -> void:
	var tent_mat: StandardMaterial3D = make_material(COL_CRIMSON, 0.0, 0.05, 0.8)
	var cream_mat: StandardMaterial3D = make_material(COL_TENT_CREAM, 0.0, 0.0, 0.85)
	var oak_mat: StandardMaterial3D = make_material(COL_OAK, 0.0, 0.0, 0.8)
	var gold_mat: StandardMaterial3D = make_material(COL_GOLD, 0.15, 0.55, 0.4)

	_add_mesh(parent, _box(Vector3(1.9, 0.9, 1.9)), cream_mat, Vector3(0.0, 0.45, 0.0))
	_add_mesh(parent, _prism(Vector3(2.2, 1.15, 2.2)), tent_mat, Vector3(0.0, 1.45, 0.0))
	_add_mesh(parent, _cyl(0.06, 0.06, 2.6, 6), oak_mat, Vector3(0.0, 1.3, 0.0))
	_add_mesh(parent, _box(Vector3(0.65, 0.36, 0.06)), gold_mat, Vector3(0.32, 2.38, 0.0))
	_add_mesh(parent, _box(Vector3(0.65, 0.55, 0.65)), oak_mat, Vector3(1.25, 0.28, 0.72), Vector3(0.0, 18.0, 0.0))
	_add_mesh(parent, _box(Vector3(0.55, 0.48, 0.55)), oak_mat, Vector3(-1.18, 0.24, -0.68), Vector3(0.0, -24.0, 0.0))


static func spawn_burst_particles(
	parent: Node,
	world_pos: Vector3,
	color: Color,
	amount: int = 16,
	speed: float = 7.0,
	scale_size: float = 0.22
) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var particles: CPUParticles3D = CPUParticles3D.new()
	particles.amount = amount
	particles.lifetime = 0.55
	particles.one_shot = true
	particles.explosiveness = 0.92
	particles.emitting = true
	particles.direction = Vector3(0.0, 1.0, 0.0)
	particles.spread = 85.0
	particles.initial_velocity_min = speed * 0.55
	particles.initial_velocity_max = speed * 1.15
	particles.gravity = Vector3(0.0, -18.0, 0.0)
	particles.scale_amount_min = scale_size * 0.6
	particles.scale_amount_max = scale_size * 1.35

	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = Vector3(1.0, 1.0, 1.0)
	particles.mesh = mesh
	var mat: StandardMaterial3D = make_material(color, 0.4, 0.0, 0.7)
	mesh.material = mat

	parent.add_child(particles)
	particles.global_position = world_pos
	particles.finished.connect(particles.queue_free)


static func spawn_shockwave_ring(
	parent: Node,
	world_pos: Vector3,
	max_radius: float,
	color: Color,
	duration: float = 0.45
) -> void:
	if parent == null or not is_instance_valid(parent):
		return
	var ring: MeshInstance3D = MeshInstance3D.new()
	var cyl: CylinderMesh = _cyl(1.0, 1.0, 0.14, 28)
	var mat: StandardMaterial3D = make_material(color, 2.0, 0.0, 0.4, 0.72)
	ring.mesh = cyl
	ring.material_override = mat
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(ring)
	ring.global_position = Vector3(world_pos.x, 0.18, world_pos.z)
	ring.scale = Vector3(0.4, 1.0, 0.4)

	var tween: Tween = ring.create_tween()
	tween.set_parallel(true)
	tween.tween_property(ring, "scale", Vector3(max_radius, 1.0, max_radius), duration).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tween.tween_property(mat, "albedo_color:a", 0.0, duration).set_ease(Tween.EASE_IN)
	tween.chain().tween_callback(ring.queue_free)


static func flash_node_meshes(root: Node3D, duration: float = 0.08) -> void:
	if root == null or not is_instance_valid(root) or not root.is_inside_tree():
		return
	var entries: Array[Dictionary] = []
	_collect_meshes(root, entries)
	if entries.is_empty():
		return
	var flash_mat: StandardMaterial3D = get_flash_material()
	for entry: Dictionary in entries:
		var raw_mesh: Variant = entry["mesh"]
		if not is_instance_valid(raw_mesh):
			continue
		var mi: MeshInstance3D = raw_mesh as MeshInstance3D
		if mi != null:
			mi.material_override = flash_mat
	var timer: SceneTreeTimer = root.get_tree().create_timer(duration)
	timer.timeout.connect(func() -> void:
		for entry: Dictionary in entries:
			var raw_mesh: Variant = entry["mesh"]
			if not is_instance_valid(raw_mesh):
				continue
			var mi: MeshInstance3D = raw_mesh as MeshInstance3D
			if mi != null:
				var raw_prev: Variant = entry["prev"]
				mi.material_override = (raw_prev as Material) if (raw_prev != null and is_instance_valid(raw_prev)) else null
	)


static func _collect_meshes(node: Node, out: Array[Dictionary]) -> void:
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		out.append({"mesh": mi, "prev": mi.material_override})
	for child: Node in node.get_children():
		_collect_meshes(child, out)
