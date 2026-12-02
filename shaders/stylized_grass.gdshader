shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform vec3 base_color : source_color = vec3(0.18, 0.31, 0.14);
uniform vec3 tip_color : source_color = vec3(0.46, 0.60, 0.25);
uniform vec3 player_pos = vec3(0.0, 0.0, 0.0);
uniform float push_radius = 2.8;
uniform float wind_strength = 0.24;
uniform float wind_speed = 1.85;

varying float v_tip;

void vertex() {
	float tip = clamp(VERTEX.y * 1.35, 0.0, 1.0);
	v_tip = tip;
	float bend_weight = tip * tip;

	vec3 world_root = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;

	// Dual-sine wind wave in world XZ
	float wave_a = sin(TIME * wind_speed + world_root.x * 0.85 + world_root.z * 0.65);
	float wave_b = cos(TIME * (wind_speed * 1.47) + world_root.x * 1.9 - world_root.z * 1.35);
	vec3 wind_offset = vec3(
		(wave_a * 0.7 + wave_b * 0.3) * wind_strength,
		0.0,
		(wave_a * 0.45 - wave_b * 0.4) * wind_strength
	) * bend_weight;

	// Radial horizontal push + slight vertical squash away from player_pos
	vec3 to_blade = world_root - player_pos;
	vec2 xz_delta = to_blade.xz;
	float dist = length(xz_delta);
	float safe_radius = max(push_radius, 0.001);
	float push_factor = 1.0 - smoothstep(0.0, safe_radius, dist);
	float vert_factor = 1.0 - smoothstep(1.5, 4.0, abs(to_blade.y));
	push_factor *= vert_factor;

	vec2 push_dir = dist > 0.001 ? (xz_delta / dist) : vec2(1.0, 0.0);
	vec3 push_offset = vec3(
		push_dir.x * push_factor * 0.85 * tip,
		-push_factor * 0.36 * bend_weight,
		push_dir.y * push_factor * 0.85 * tip
	);

	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_pos += wind_offset + push_offset;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world_pos, 1.0)).xyz;

	// Upward-biased stylized normal for soft foliage shading
	NORMAL = vec3(0.0, 1.0, 0.0);
}

void fragment() {
	ALBEDO = mix(base_color, tip_color, v_tip) * COLOR.rgb;
	ROUGHNESS = 0.88;
}
