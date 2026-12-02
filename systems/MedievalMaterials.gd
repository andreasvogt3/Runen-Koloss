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

const TEX_SIZE: int = 128

static var _cache: Dictionary = {}
static var _tinted_cache: Dictionary = {}


static func get_material(mat_type: MatType) -> StandardMaterial3D:
	var key: int = mat_type as int
	if _cache.has(key):
		var cached: StandardMaterial3D = _cache[key] as StandardMaterial3D
		if cached != null:
			return cached
	var mat: StandardMaterial3D = _build_material(mat_type)
	_cache[key] = mat
	return mat


static func make_tinted_pbr(mat_type: MatType, tint: Color, emission_strength: float = 0.0) -> StandardMaterial3D:
	var key: String = "%d_%s_%.2f" % [mat_type as int, tint.to_html(true), emission_strength]
	if _tinted_cache.has(key):
		var cached: StandardMaterial3D = _tinted_cache[key] as StandardMaterial3D
		if cached != null:
			return cached
	var base: StandardMaterial3D = get_material(mat_type)
	var mat: StandardMaterial3D = base.duplicate() as StandardMaterial3D
	mat.albedo_color = tint
	if emission_strength > 0.0:
		mat.emission_enabled = true
		mat.emission = tint
		mat.emission_energy_multiplier = emission_strength
	_tinted_cache[key] = mat
	return mat


static func _build_material(mat_type: MatType) -> StandardMaterial3D:
	match mat_type:
		MatType.WEATHERED_STONE:
			return _make_pbr(Color(0.49, 0.51, 0.54, 1.0), Color(0.32, 0.34, 0.36, 1.0), 0.08, 0.86, 0.055, 1.1, FastNoiseLite.TYPE_CELLULAR, 0.45)
		MatType.COBBLESTONE:
			return _make_pbr(Color(0.46, 0.47, 0.49, 1.0), Color(0.26, 0.27, 0.29, 1.0), 0.05, 0.82, 0.09, 1.6, FastNoiseLite.TYPE_CELLULAR, 0.38)
		MatType.DARK_OAK:
			return _make_wood_pbr(Color(0.36, 0.23, 0.13, 1.0), Color(0.22, 0.13, 0.07, 1.0), 0.80)
		MatType.LIGHT_TIMBER:
			return _make_wood_pbr(Color(0.56, 0.39, 0.24, 1.0), Color(0.40, 0.27, 0.15, 1.0), 0.78)
		MatType.PLASTER_HALF_TIMBER:
			return _make_pbr(Color(0.86, 0.82, 0.74, 1.0), Color(0.73, 0.68, 0.59, 1.0), 0.0, 0.90, 0.04, 0.5, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.75)
		MatType.THATCH_ROOF:
			return _make_pbr(Color(0.73, 0.59, 0.30, 1.0), Color(0.52, 0.40, 0.18, 1.0), 0.0, 0.92, 0.07, 1.2, FastNoiseLite.TYPE_SIMPLEX, 0.65)
		MatType.SLATE_ROOF:
			return _make_pbr(Color(0.26, 0.30, 0.36, 1.0), Color(0.18, 0.21, 0.26, 1.0), 0.12, 0.66, 0.04, 0.9, FastNoiseLite.TYPE_CELLULAR, 0.45)
		MatType.FORGED_IRON:
			return _make_pbr(Color(0.32, 0.34, 0.38, 1.0), Color(0.20, 0.21, 0.24, 1.0), 0.78, 0.42, 0.05, 0.7, FastNoiseLite.TYPE_SIMPLEX, 0.55)
		MatType.BURNISHED_GOLD:
			return _make_pbr(Color(0.92, 0.73, 0.26, 1.0), Color(0.72, 0.54, 0.16, 1.0), 0.85, 0.30, 0.04, 0.4, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.6)
		MatType.MOSS_GROUND:
			return _make_pbr(Color(0.35, 0.48, 0.26, 1.0), Color(0.24, 0.34, 0.18, 1.0), 0.0, 0.92, 0.025, 0.8, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.45)
		MatType.MUD_ROAD:
			return _make_pbr(Color(0.41, 0.34, 0.25, 1.0), Color(0.29, 0.23, 0.16, 1.0), 0.0, 0.90, 0.035, 0.9, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.45)
		MatType.GOLDEN_WHEAT:
			return _make_pbr(Color(0.86, 0.69, 0.24, 1.0), Color(0.68, 0.51, 0.15, 1.0), 0.0, 0.88, 0.06, 1.0, FastNoiseLite.TYPE_SIMPLEX, 0.5)
		MatType.WATER_STREAM:
			var wmat: StandardMaterial3D = _make_pbr(Color(0.18, 0.44, 0.60, 1.0), Color(0.12, 0.33, 0.48, 1.0), 0.15, 0.18, 0.03, 0.5, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.5)
			wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			wmat.albedo_color.a = 0.84
			return wmat
		MatType.CRIMSON_CLOTH:
			return _make_pbr(Color(0.72, 0.20, 0.20, 1.0), Color(0.54, 0.14, 0.14, 1.0), 0.0, 0.88, 0.05, 0.5, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.6)
		MatType.BANNER_BLUE:
			return _make_pbr(Color(0.19, 0.38, 0.68, 1.0), Color(0.13, 0.28, 0.52, 1.0), 0.0, 0.85, 0.05, 0.5, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.6)
		MatType.BANNER_GOLD:
			return _make_pbr(Color(0.88, 0.69, 0.22, 1.0), Color(0.70, 0.52, 0.14, 1.0), 0.2, 0.65, 0.04, 0.5, FastNoiseLite.TYPE_SIMPLEX_SMOOTH, 0.6)
		MatType.RUNE_GLOW:
			var rmat: StandardMaterial3D = StandardMaterial3D.new()
			rmat.albedo_color = Color(0.28, 0.78, 1.0, 1.0)
			rmat.emission_enabled = true
			rmat.emission = Color(0.22, 0.72, 1.0, 1.0)
			rmat.emission_energy_multiplier = 2.4
			rmat.roughness = 0.22
			rmat.metallic = 0.15
			return rmat
		MatType.FIRE_GLOW:
			var fmat: StandardMaterial3D = StandardMaterial3D.new()
			fmat.albedo_color = Color(1.0, 0.46, 0.15, 1.0)
			fmat.emission_enabled = true
			fmat.emission = Color(1.0, 0.38, 0.10, 1.0)
			fmat.emission_energy_multiplier = 2.6
			fmat.roughness = 0.35
			return fmat
	return StandardMaterial3D.new()


static func _make_pbr(
	light_col: Color,
	dark_col: Color,
	metallic: float,
	roughness: float,
	freq: float,
	normal_strength: float,
	noise_type: FastNoiseLite.NoiseType,
	triplanar_scale: float
) -> StandardMaterial3D:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.noise_type = noise_type
	noise.frequency = freq
	noise.fractal_octaves = 3
	noise.seed = int(abs(light_col.r * 1000.0 + dark_col.g * 500.0 + freq * 900.0))

	var grad: Gradient = Gradient.new()
	grad.set_color(0, dark_col)
	grad.set_color(1, light_col)

	var albedo_tex: NoiseTexture2D = NoiseTexture2D.new()
	albedo_tex.width = TEX_SIZE
	albedo_tex.height = TEX_SIZE
	albedo_tex.seamless = true
	albedo_tex.noise = noise
	albedo_tex.color_ramp = grad

	var normal_tex: NoiseTexture2D = NoiseTexture2D.new()
	normal_tex.width = TEX_SIZE
	normal_tex.height = TEX_SIZE
	normal_tex.seamless = true
	normal_tex.as_normal_map = true
	normal_tex.bump_strength = normal_strength * 4.5
	normal_tex.noise = noise

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_texture = albedo_tex
	mat.normal_enabled = true
	mat.normal_texture = normal_tex
	mat.normal_scale = normal_strength
	mat.metallic = metallic
	mat.roughness = roughness
	mat.uv1_triplanar = true
	mat.uv1_scale = Vector3(triplanar_scale, triplanar_scale, triplanar_scale)
	return mat


static func _make_wood_pbr(light_col: Color, dark_col: Color, roughness: float) -> StandardMaterial3D:
	var mat: StandardMaterial3D = _make_pbr(light_col, dark_col, 0.0, roughness, 0.07, 0.9, FastNoiseLite.TYPE_SIMPLEX, 0.8)
	mat.uv1_scale = Vector3(0.45, 2.2, 0.45)
	return mat
