shader_type spatial;
render_mode blend_mix, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 stone_color : source_color = vec3(0.36, 0.39, 0.42);
uniform vec3 vein_color : source_color = vec3(0.22, 0.72, 1.0);
uniform float evolution_stage = 0.0;
uniform float overload_factor = 0.0;
uniform float pulse_speed = 2.4;

varying vec3 v_local_pos;

float hash31(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

void vertex() {
	v_local_pos = VERTEX;
}

void fragment() {
	vec3 p = normalize(v_local_pos + vec3(0.0001));
	float lat_band = abs(sin(p.y * 10.0 + sin(p.x * 7.0) * 1.4));
	float lon_band = abs(cos(atan(p.z, p.x) * 4.0 + p.y * 4.5));
	float vein_mask = smoothstep(0.90, 0.99, 1.0 - min(lat_band, lon_band));
	float crack_mask = smoothstep(0.84, 0.98, abs(sin(p.x * 13.0 + p.z * 9.0 + TIME * 1.8)));

	float stage_glow = clamp(evolution_stage * 0.32, 0.15, 1.45);
	float pulse = 0.78 + 0.22 * sin(TIME * pulse_speed + p.y * 4.0);
	float overload_flicker = 0.65 + 0.35 * sin(TIME * 16.0 + p.x * 9.0);
	vec3 overload_col = vec3(1.0, 0.28, 0.10);

	vec3 active_vein = mix(vein_color, overload_col, clamp(overload_factor * 0.82, 0.0, 1.0));
	float vein_vis = vein_mask * clamp(0.25 + evolution_stage * 0.26, 0.25, 1.0);
	float crack_vis = crack_mask * clamp((evolution_stage - 2.0) * 0.45 + overload_factor * 0.95, 0.0, 1.0);

	float grain = hash31(floor(v_local_pos * 18.0)) * 0.07;
	vec3 base_stone = stone_color * (0.94 + grain);
	vec3 lit_stone = mix(base_stone, active_vein * 0.65, vein_vis * 0.45);

	ALBEDO = lit_stone;
	ROUGHNESS = mix(0.82, 0.28, clamp(vein_vis + crack_vis, 0.0, 1.0));
	METALLIC = mix(0.08, 0.42, clamp(vein_vis, 0.0, 1.0));
	EMISSION = active_vein * (vein_vis * stage_glow * pulse * 1.55 + crack_vis * overload_flicker * 2.3);
}
