class_name MedievalMaterials
extends RefCounted

## Prozeduraler PBR-Material-Generator (NoiseTexture2D + FastNoiseLite fuer Albedo & Normal-Maps).

enum MatType {
	WEATHERED_STONE,
	COBBLESTONE,
	DARK_OAK,
	LIGHT_TIMBER,
	PLASTER_HALF_TIMBER,
	THATCH_ROOF,
	SLATE_ROOF,
	FORGED_IRON,
	BURNISHED_GOLD,
	MOSS_GROUND,
	MUD_ROAD,
	GOLDEN_WHEAT,
	WATER_STREAM,
	CRIMSON_CLOTH,
	BANNER_BLUE,
	BANNER_GOLD,
	RUNE_GLOW,
	FIRE_GLOW
}

const TEX_SIZE: int = 256
const WATER_SHADER_PATH: String = "res://shaders/medieval_water.gdshader"
const BANNER_SHADER_PATH: String = "res://shaders/banner_wave.gdshader"
const RUNE_SHADER_PATH: String = "res://shaders/rune_energy.gdshader"

static var _cache: Dictionary = {}
static var _tinted_cache: Dictionary = {}
static var _shader_cache: Dictionary = {}


static func get_material(mat_type: MatType) -> StandardMaterial3D:
	var key: int = mat_type as int
	if _cache.has(key):
		var raw_cached: Variant = _cache[key]
		if is_instance_valid(raw_cached):
			var cached: StandardMaterial3D = raw_cached as StandardMaterial3D
			if cached != null:
				return cached
	var mat: StandardMaterial3D = _build_material(mat_type)
	_cache[key] = mat
	return mat


static func make_tinted_pbr(mat_type: MatType, tint: Color, emission_strength: float = 0.0) -> StandardMaterial3D:
	var key: String = "%d_%s_%.2f" % [mat_type as int, tint.to_html(true), emission_strength]
	if _tinted_cache.has(key):
		var raw_cached: Variant = _tinted_cache[key]
		if is_instance_valid(raw_cached):
			var cached: StandardMaterial3D = raw_cached as StandardMaterial3D
			if cached != null:
				return cached
	var base: StandardMaterial3D = get_material(mat_type)
	var dup_res: Resource = base.duplicate()
	if not is_instance_valid(dup_res):
		return base
	var mat: StandardMaterial3D = dup_res as StandardMaterial3D
	if mat == null:
		return base
	mat.albedo_color = tint
	if emission_strength > 0.0:
		mat.emission_enabled = true
		mat.emission = tint
		mat.emission_energy_multiplier = emission_strength
	_tinted_cache[key] = mat
	return mat


static func clear_cache() -> void:
	_cache.clear()
	_tinted_cache.clear()
	_shader_cache.clear()


static func get_water_shader_material() -> ShaderMaterial:
	var key: String = "water"
	if _shader_cache.has(key):
		var raw: Variant = _shader_cache[key]
		if is_instance_valid(raw):
			var cached: ShaderMaterial = raw as ShaderMaterial
			if cached != null:
				return cached
	var mat: ShaderMaterial = ShaderMaterial.new()
	var sh: Resource = load(WATER_SHADER_PATH)
	if is_instance_valid(sh) and sh is Shader:
		mat.shader = sh as Shader
	_shader_cache[key] = mat
	return mat


static func get_banner_shader_material(cloth_col: Color, trim_col: Color = Color.GOLD) -> ShaderMaterial:
	var key: String = "banner_%s_%s" % [cloth_col.to_html(false), trim_col.to_html(false)]
	if _shader_cache.has(key):
		var raw: Variant = _shader_cache[key]
		if is_instance_valid(raw):
			var cached: ShaderMaterial = raw as ShaderMaterial
			if cached != null:
				return cached
	var mat: ShaderMaterial = ShaderMaterial.new()
	var sh: Resource = load(BANNER_SHADER_PATH)
	if is_instance_valid(sh) and sh is Shader:
		mat.shader = sh as Shader
		mat.set_shader_parameter("cloth_color", Vector3(cloth_col.r, cloth_col.g, cloth_col.b))
		mat.set_shader_parameter("trim_color", Vector3(trim_col.r, trim_col.g, trim_col.b))
	_shader_cache[key] = mat
	return mat


static func get_rune_shader_material(core_col: Color = Color.DODGER_BLUE, rim_col: Color = Color.CYAN, emission_power: float = 2.6) -> ShaderMaterial:
	var key: String = "rune_%s_%s_%.2f" % [core_col.to_html(false), rim_col.to_html(false), emission_power]
	if _shader_cache.has(key):
		var raw: Variant = _shader_cache[key]
		if is_instance_valid(raw):
			var cached: ShaderMaterial = raw as ShaderMaterial
			if cached != null:
				return cached
	var mat: ShaderMaterial = ShaderMaterial.new()
	var sh: Resource = load(RUNE_SHADER_PATH)
	if is_instance_valid(sh) and sh is Shader:
		mat.shader = sh as Shader
		mat.set_shader_parameter("core_color", Vector3(core_col.r, core_col.g, core_col.b))
		mat.set_shader_parameter("rim_color", Vector3(rim_col.r, rim_col.g, rim_col.b))
		mat.set_shader_parameter("emission_power", emission_power)
	_shader_cache[key] = mat
	return mat


static func _build_material(mat_type: MatType) -> StandardMaterial3D:
	match mat_type:
		MatType.WEATHERED_STONE:
			return _make_pbr(
				Color(0.68, 0.70, 0.72, 1.0),
				Color(0.47, 0.49, 0.52, 1.0),
				Color(0.24, 0.25, 0.28, 1.0),
				0.06, 0.95, 0.66, 0.065, 1.55,
				FastNoiseLite.TYPE_CELLULAR, Vector3(0.48, 0.48, 0.48),
				4, FastNoiseLite.FRACTAL_FBM, FastNoiseLite.RETURN_DISTANCE2_SUB
			)
		MatType.COBBLESTONE:
			return _make_pbr(
				Color(0.62, 0.63, 0.65, 1.0),
				Color(0.42, 0.43, 0.46, 1.0),
				Color(0.16, 0.16, 0.18, 1.0),
				0.05, 0.98, 0.50, 0.095, 1.95,
				FastNoiseLite.TYPE_CELLULAR, Vector3(0.42, 0.42, 0.42),
				4, FastNoiseLite.FRACTAL_FBM, FastNoiseLite.RETURN_DISTANCE2_SUB
			)
		MatType.DARK_OAK:
			return _make_wood_pbr(
				Color(0.44, 0.28, 0.15, 1.0),
				Color(0.28, 0.17, 0.09, 1.0),
				Color(0.14, 0.08, 0.04, 1.0),
				0.92, 0.56, 0.095, 1.35,
				Vector3(0.36, 2.75, 0.36)
			)
		MatType.LIGHT_TIMBER:
			return _make_wood_pbr(
				Color(0.72, 0.52, 0.31, 1.0),
				Color(0.50, 0.34, 0.19, 1.0),
				Color(0.28, 0.17, 0.09, 1.0),
				0.90, 0.58, 0.085, 1.25,
				Vector3(0.40, 2.55, 0.40)
			)
		MatType.PLASTER_HALF_TIMBER:
			return _make_pbr(
				Color(0.92, 0.88, 0.80, 1.0),
				Color(0.80, 0.75, 0.66, 1.0),
				Color(0.64, 0.58, 0.49, 1.0),
				0.0, 0.98, 0.82, 0.055, 0.80,
				FastNoiseLite.TYPE_SIMPLEX_SMOOTH, Vector3(0.75, 0.75, 0.75)
			)
		MatType.THATCH_ROOF:
			return _make_pbr(
				Color(0.84, 0.69, 0.34, 1.0),
				Color(0.62, 0.48, 0.20, 1.0),
				Color(0.34, 0.24, 0.09, 1.0),
				0.0, 0.98, 0.84, 0.11, 1.65,
				FastNoiseLite.TYPE_SIMPLEX, Vector3(1.15, 0.38, 1.15)
			)
		MatType.SLATE_ROOF:
			return _make_pbr(
				Color(0.36, 0.42, 0.50, 1.0),
				Color(0.22, 0.27, 0.34, 1.0),
				Color(0.11, 0.14, 0.19, 1.0),
				0.18, 0.78, 0.36, 0.065, 1.45,
				FastNoiseLite.TYPE_CELLULAR, Vector3(0.55, 0.42, 0.90),
				4, FastNoiseLite.FRACTAL_FBM, FastNoiseLite.RETURN_DISTANCE2_SUB
			)
		MatType.FORGED_IRON:
			return _make_pbr(
				Color(0.52, 0.56, 0.62, 1.0),
				Color(0.28, 0.31, 0.36, 1.0),
				Color(0.22, 0.14, 0.10, 1.0),
				0.92, 0.74, 0.24, 0.075, 1.25,
				FastNoiseLite.TYPE_CELLULAR, Vector3(0.65, 0.65, 0.65),
				4, FastNoiseLite.FRACTAL_FBM, FastNoiseLite.RETURN_DISTANCE, 0.45
			)
		MatType.BURNISHED_GOLD:
			return _make_pbr(
				Color(1.0, 0.85, 0.40, 1.0),
				Color(0.86, 0.66, 0.20, 1.0),
				Color(0.48, 0.31, 0.07, 1.0),
				0.94, 0.44, 0.16, 0.055, 0.70,
				FastNoiseLite.TYPE_SIMPLEX_SMOOTH, Vector3(0.65, 0.65, 0.65),
				4, FastNoiseLite.FRACTAL_FBM, FastNoiseLite.RETURN_DISTANCE, 0.78
			)
		MatType.MOSS_GROUND:
			return _make_pbr(
				Color(0.48, 0.60, 0.29, 1.0),
				Color(0.31, 0.46, 0.21, 1.0),
				Color(0.16, 0.25, 0.11, 1.0),
				0.0, 0.74, 0.96, 0.042, 1.25,
				FastNoiseLite.TYPE_SIMPLEX_SMOOTH, Vector3(0.42, 0.42, 0.42)
			)
		MatType.MUD_ROAD:
			return _make_pbr(
				Color(0.50, 0.41, 0.30, 1.0),
				Color(0.34, 0.26, 0.18, 1.0),
				Color(0.16, 0.11, 0.07, 1.0),
				0.02, 0.26, 0.94, 0.052, 1.35,
				FastNoiseLite.TYPE_SIMPLEX, Vector3(0.45, 0.45, 0.45)
			)
		MatType.GOLDEN_WHEAT:
			return _make_pbr(
				Color(0.95, 0.80, 0.30, 1.0),
				Color(0.78, 0.60, 0.17, 1.0),
				Color(0.48, 0.33, 0.08, 1.0),
				0.0, 0.94, 0.70, 0.085, 1.35,
				FastNoiseLite.TYPE_SIMPLEX, Vector3(0.60, 0.60, 0.60),
				4, FastNoiseLite.FRACTAL_RIDGED
			)
		MatType.WATER_STREAM:
			var wmat: StandardMaterial3D = _make_pbr(
				Color(0.36, 0.68, 0.84, 1.0),
				Color(0.15, 0.42, 0.58, 1.0),
				Color(0.06, 0.22, 0.36, 1.0),
				0.22, 0.22, 0.06, 0.048, 0.95,
				FastNoiseLite.TYPE_SIMPLEX_SMOOTH, Vector3(0.50, 0.50, 0.50)
			)
			wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			wmat.albedo_color.a = 0.82
			return wmat
		MatType.CRIMSON_CLOTH:
			return _make_pbr(
				Color(0.86, 0.30, 0.28, 1.0),
				Color(0.68, 0.16, 0.17, 1.0),
				Color(0.40, 0.08, 0.09, 1.0),
				0.0, 0.96, 0.74, 0.11, 0.85,
				FastNoiseLite.TYPE_SIMPLEX, Vector3(0.75, 0.75, 0.75)
			)
		MatType.BANNER_BLUE:
			return _make_pbr(
				Color(0.32, 0.54, 0.84, 1.0),
				Color(0.18, 0.37, 0.66, 1.0),
				Color(0.08, 0.18, 0.38, 1.0),
				0.04, 0.94, 0.70, 0.11, 0.85,
				FastNoiseLite.TYPE_SIMPLEX, Vector3(0.75, 0.75, 0.75)
			)
		MatType.BANNER_GOLD:
			return _make_pbr(
				Color(0.98, 0.82, 0.34, 1.0),
				Color(0.84, 0.64, 0.18, 1.0),
				Color(0.54, 0.36, 0.08, 1.0),
				0.32, 0.74, 0.38, 0.09, 0.75,
				FastNoiseLite.TYPE_SIMPLEX, Vector3(0.70, 0.70, 0.70),
				4, FastNoiseLite.FRACTAL_FBM, FastNoiseLite.RETURN_DISTANCE, 0.12
			)
		MatType.RUNE_GLOW:
			return _make_emissive_pbr(
				Color(0.75, 0.96, 1.0, 1.0),
				Color(0.22, 0.76, 1.0, 1.0),
				Color(0.06, 0.24, 0.58, 1.0),
				Color(0.82, 0.98, 1.0, 1.0),
				Color(0.20, 0.74, 1.0, 1.0),
				Color(0.06, 0.26, 0.66, 1.0),
				0.22, 0.12, 0.36, 0.08, 0.95, 2.8, Vector3(0.85, 0.85, 0.85)
			)
		MatType.FIRE_GLOW:
			return _make_emissive_pbr(
				Color(1.0, 0.88, 0.42, 1.0),
				Color(1.0, 0.42, 0.08, 1.0),
				Color(0.24, 0.05, 0.02, 1.0),
				Color(1.0, 0.86, 0.36, 1.0),
				Color(1.0, 0.36, 0.06, 1.0),
				Color(0.14, 0.02, 0.01, 1.0),
				0.04, 0.22, 0.78, 0.085, 1.15, 3.2, Vector3(0.90, 0.90, 0.90)
			)
	return StandardMaterial3D.new()


static func _make_noise(
	noise_type: FastNoiseLite.NoiseType,
	freq: float,
	seed_val: int,
	octaves: int = 4,
	fractal_type: FastNoiseLite.FractalType = FastNoiseLite.FRACTAL_FBM,
	cellular_return: FastNoiseLite.CellularReturnType = FastNoiseLite.RETURN_DISTANCE
) -> FastNoiseLite:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.noise_type = noise_type
	noise.frequency = freq
	noise.fractal_octaves = octaves
	noise.fractal_lacunarity = 2.15
	noise.fractal_gain = 0.52
	noise.fractal_type = fractal_type
	noise.seed = seed_val
	if noise_type == FastNoiseLite.TYPE_CELLULAR:
		noise.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
		noise.cellular_return_type = cellular_return
		noise.cellular_jitter = 0.85
	return noise


static func _make_gradient_3(dark_col: Color, mid_col: Color, light_col: Color, mid_offset: float = 0.48) -> Gradient:
	var grad: Gradient = Gradient.new()
	grad.set_color(0, dark_col)
	grad.set_color(1, light_col)
	grad.add_point(mid_offset, mid_col)
	return grad


static func _make_noise_texture(
	noise: FastNoiseLite,
	grad: Gradient,
	as_normal: bool = false,
	bump_strength: float = 4.5
) -> NoiseTexture2D:
	var tex: NoiseTexture2D = NoiseTexture2D.new()
	tex.width = TEX_SIZE
	tex.height = TEX_SIZE
	tex.seamless = true
	tex.noise = noise
	if as_normal:
		tex.as_normal_map = true
		tex.bump_strength = bump_strength
	elif grad != null:
		tex.color_ramp = grad
	return tex


static func _make_pbr(
	light_col: Color,
	mid_col: Color,
	dark_col: Color,
	metallic: float,
	roughness_dark: float,
	roughness_light: float,
	freq: float,
	normal_strength: float,
	noise_type: FastNoiseLite.NoiseType,
	triplanar_scale: Vector3,
	octaves: int = 4,
	fractal_type: FastNoiseLite.FractalType = FastNoiseLite.FRACTAL_FBM,
	cellular_return: FastNoiseLite.CellularReturnType = FastNoiseLite.RETURN_DISTANCE,
	metallic_dark: float = -1.0,
	emission_grad: Gradient = null,
	emission_energy: float = 0.0
) -> StandardMaterial3D:
	var seed_val: int = int(abs(light_col.r * 1000.0 + dark_col.g * 500.0 + mid_col.b * 250.0 + freq * 900.0))
	var noise: FastNoiseLite = _make_noise(noise_type, freq, seed_val, octaves, fractal_type, cellular_return)

	var albedo_grad: Gradient = _make_gradient_3(dark_col, mid_col, light_col, 0.46)
	var albedo_tex: NoiseTexture2D = _make_noise_texture(noise, albedo_grad)

	var bump_strength: float = clampf(normal_strength * 4.5, 2.0, 9.5)
	var normal_tex: NoiseTexture2D = _make_noise_texture(noise, null, true, bump_strength)

	var rough_mid: float = lerpf(roughness_dark, roughness_light, 0.45)
	var rough_grad: Gradient = _make_gradient_3(
		Color(roughness_dark, roughness_dark, roughness_dark, 1.0),
		Color(rough_mid, rough_mid, rough_mid, 1.0),
		Color(roughness_light, roughness_light, roughness_light, 1.0),
		0.48
	)
	var rough_tex: NoiseTexture2D = _make_noise_texture(noise, rough_grad)

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = albedo_tex
	mat.normal_enabled = true
	mat.normal_texture = normal_tex
	mat.normal_scale = normal_strength
	mat.roughness = 1.0
	mat.roughness_texture = rough_tex
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED

	if metallic_dark >= 0.0:
		var metal_mid: float = lerpf(metallic_dark, metallic, 0.5)
		var metal_grad: Gradient = _make_gradient_3(
			Color(metallic_dark, metallic_dark, metallic_dark, 1.0),
			Color(metal_mid, metal_mid, metal_mid, 1.0),
			Color(metallic, metallic, metallic, 1.0),
			0.45
		)
		mat.metallic = 1.0
		mat.metallic_texture = _make_noise_texture(noise, metal_grad)
		mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	else:
		mat.metallic = metallic

	if emission_grad != null and emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = Color.WHITE
		mat.emission_texture = _make_noise_texture(noise, emission_grad)
		mat.emission_energy_multiplier = emission_energy

	mat.uv1_triplanar = true
	mat.uv1_scale = triplanar_scale
	return mat


static func _make_wood_pbr(
	light_col: Color,
	mid_col: Color,
	dark_col: Color,
	roughness_dark: float,
	roughness_light: float,
	freq: float,
	normal_strength: float,
	triplanar_scale: Vector3
) -> StandardMaterial3D:
	return _make_pbr(
		light_col,
		mid_col,
		dark_col,
		0.0,
		roughness_dark,
		roughness_light,
		freq,
		normal_strength,
		FastNoiseLite.TYPE_SIMPLEX,
		triplanar_scale,
		4,
		FastNoiseLite.FRACTAL_RIDGED
	)


static func _make_emissive_pbr(
	vein_albedo: Color,
	mid_albedo: Color,
	crust_albedo: Color,
	vein_emission: Color,
	mid_emission: Color,
	crust_emission: Color,
	metallic: float,
	roughness_vein: float,
	roughness_crust: float,
	freq: float,
	normal_strength: float,
	emission_energy: float,
	triplanar_scale: Vector3
) -> StandardMaterial3D:
	var emission_grad: Gradient = _make_gradient_3(vein_emission, mid_emission, crust_emission, 0.35)
	return _make_pbr(
		crust_albedo,
		mid_albedo,
		vein_albedo,
		metallic,
		roughness_vein,
		roughness_crust,
		freq,
		normal_strength,
		FastNoiseLite.TYPE_CELLULAR,
		triplanar_scale,
		4,
		FastNoiseLite.FRACTAL_FBM,
		FastNoiseLite.RETURN_DISTANCE2_SUB,
		-1.0,
		emission_grad,
		emission_energy
	)
