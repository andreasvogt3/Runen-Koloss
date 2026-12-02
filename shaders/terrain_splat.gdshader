shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 base_col_a : source_color = vec3(0.24, 0.36, 0.19);
uniform vec3 base_col_b : source_color = vec3(0.32, 0.44, 0.23);
uniform vec3 road_col_a : source_color = vec3(0.38, 0.33, 0.27);
uniform vec3 road_col_b : source_color = vec3(0.48, 0.43, 0.36);
uniform vec3 rock_col : source_color = vec3(0.37, 0.39, 0.42);
uniform vec3 mud_col : source_color = vec3(0.29, 0.22, 0.16);
uniform float macro_scale = 0.032;
uniform float detail_scale = 0.28;
uniform float cloud_speed = 0.018;
uniform float cloud_strength = 0.14;
uniform float slope_rock_strength = 0.65;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash21(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm2(vec2 p) {
	float val = 0.0;
	float amp = 0.5;
	mat2 rot = mat2(vec2(0.80, -0.60), vec2(0.60, 0.80));
	for (int i = 0; i < 4; i++) {
		val += amp * noise2(p);
		p = rot * p * 2.03 + vec2(17.1, 31.7);
		amp *= 0.5;
	}
	return val;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 xz = v_world_pos.xz;

	float macro_n = fbm2(xz * macro_scale);
	float mid_n = fbm2(xz * (macro_scale * 2.7) + vec2(11.3, 5.7));
	float detail_n = noise2(xz * detail_scale);
	float micro_n = noise2(xz * (detail_scale * 3.1) + vec2(4.2, 9.8));

	// Automatic cliff/slope rock detection with organic noise breakup
	float flat_up = clamp(v_world_normal.y, 0.0, 1.0);
	float slope_factor = clamp((1.0 - flat_up) + (mid_n - 0.5) * 0.12, 0.0, 1.0);
	float slope_rock = smoothstep(0.16, 0.46, slope_factor) * clamp(slope_rock_strength, 0.0, 1.0);

	float w_rock = clamp(max(COLOR.g, slope_rock), 0.0, 1.0);
	float w_road = clamp(COLOR.r, 0.0, 1.0) * (1.0 - w_rock * 0.65);
	float w_mud = clamp(COLOR.b, 0.0, 1.0) * (1.0 - w_rock * 0.50);
	float max_splat = max(w_road, max(w_rock, w_mud));
	float w_grass = clamp(1.0 - max_splat, 0.0, 1.0);
	float total_w = max(w_grass + w_road + w_rock + w_mud, 0.0001);
	w_grass /= total_w;
	w_road /= total_w;
	w_rock /= total_w;
	w_mud /= total_w;

	// Grass with dappled warm/cool macro breakup
	vec3 grass_base = mix(base_col_a, base_col_b, smoothstep(0.25, 0.78, macro_n));
	vec3 grass_warm = grass_base * vec3(1.06, 1.02, 0.92);
	vec3 grass_cool = grass_base * vec3(0.91, 0.99, 1.05);
	vec3 grass_shade = mix(grass_cool, grass_warm, smoothstep(0.30, 0.70, mid_n));
	grass_shade *= 0.92 + 0.16 * detail_n;

	// Road with subtle procedural cobble/stone variation
	vec2 cobble_uv = xz * (detail_scale * 2.4);
	vec2 cobble_cell = floor(cobble_uv);
	float cobble_rnd = hash21(cobble_cell);
	vec2 cobble_jitter = vec2(hash21(cobble_cell + vec2(7.1, 2.3)), hash21(cobble_cell + vec2(13.7, 5.9))) - 0.5;
	vec2 cobble_f = fract(cobble_uv) - 0.5 + cobble_jitter * 0.24;
	float cobble_edge = smoothstep(0.33, 0.51, max(abs(cobble_f.x), abs(cobble_f.y)));
	vec3 road_shade = mix(road_col_a, road_col_b, cobble_rnd * 0.65 + detail_n * 0.35);
	road_shade = mix(road_shade, road_col_a * 0.74, cobble_edge * 0.40);
	road_shade *= 0.93 + 0.14 * micro_n;

	// Rocky cliff/slope detail with subtle horizontal strata
	float strata = noise2(vec2(xz.x * 0.14 + xz.y * 0.08, v_world_pos.y * 0.85));
	float rock_fbm = fbm2(xz * (detail_scale * 0.85) + vec2(5.1, 19.4));
	vec3 rock_shade = rock_col * (0.78 + 0.36 * rock_fbm) * (0.88 + 0.22 * strata);

	// Riverbank mud / sand / scorch detail
	float mud_fbm = fbm2(xz * (detail_scale * 1.1) + vec2(23.4, 14.9));
	vec3 mud_shade = mud_col * (0.80 + 0.38 * mud_fbm) * (0.94 + 0.12 * micro_n);

	vec3 albedo = grass_shade * w_grass + road_shade * w_road + rock_shade * w_rock + mud_shade * w_mud;

	// Slow drifting cloud shadows across sunlit terrain
	vec2 cloud_uv = xz * (macro_scale * 0.55) + vec2(TIME * cloud_speed, TIME * cloud_speed * 0.63);
	float cloud_n = fbm2(cloud_uv);
	float cloud_mask = smoothstep(0.44, 0.76, cloud_n);
	float cloud_darken = 1.0 - cloud_mask * clamp(cloud_strength, 0.0, 0.65);

	ALBEDO = albedo * cloud_darken;

	// Crisp matte roughness in [0.84, 0.95]
	float r_grass = mix(0.91, 0.95, detail_n);
	float r_road = mix(0.84, 0.90, cobble_edge);
	float r_rock = mix(0.87, 0.93, rock_fbm);
	float r_mud = mix(0.84, 0.89, mud_fbm);
	ROUGHNESS = clamp(r_grass * w_grass + r_road * w_road + r_rock * w_rock + r_mud * w_mud, 0.84, 0.95);
	SPECULAR = 0.25;
	METALLIC = 0.0;

	// Procedural micro-detail normal perturbation in view space
	float eps = 0.18;
	float h0 = detail_n * 0.55 + micro_n * 0.45 - cobble_edge * w_road * 0.40;
	float hx = noise2((xz + vec2(eps, 0.0)) * detail_scale) * 0.55 + noise2((xz + vec2(eps, 0.0)) * (detail_scale * 3.1) + vec2(4.2, 9.8)) * 0.45;
	float hz = noise2((xz + vec2(0.0, eps)) * detail_scale) * 0.55 + noise2((xz + vec2(0.0, eps)) * (detail_scale * 3.1) + vec2(4.2, 9.8)) * 0.45;
	float bump_amp = mix(0.22, 0.44, max(w_rock, w_road));
	vec3 world_bump = vec3((h0 - hx) * bump_amp, 0.0, (h0 - hz) * bump_amp);
	vec3 view_bump = (VIEW_MATRIX * vec4(world_bump, 0.0)).xyz;
	NORMAL = normalize(NORMAL + view_bump);
}
