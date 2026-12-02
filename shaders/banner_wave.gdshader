shader_type spatial;
render_mode cull_disabled, diffuse_burley;

uniform vec3 cloth_color : source_color = vec3(0.68, 0.16, 0.16);
uniform vec3 trim_color : source_color = vec3(0.86, 0.68, 0.24);
uniform float wave_amp = 0.11;
uniform float wave_speed = 3.2;

void vertex() {
	vec3 world_origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float phase = world_origin.x * 0.7 + world_origin.z * 0.9;

	// Anchor pole/top edge smoothly so flags and awnings flutter without detaching
	float free_weight = clamp(1.0 - UV.y * 0.5, 0.25, 1.0) * smoothstep(0.05, 0.85, UV.x);
	float primary_wave = sin(TIME * wave_speed + phase + VERTEX.x * 5.0 + VERTEX.y * 3.0);
	float secondary_wave = cos(TIME * (wave_speed * 1.65) + phase + VERTEX.x * 8.5 - VERTEX.y * 4.0) * 0.25;

	VERTEX.z += (primary_wave + secondary_wave) * wave_amp * free_weight;
	VERTEX.y += cos(TIME * wave_speed + phase + VERTEX.x * 4.0) * (wave_amp * 0.22) * free_weight;
}

void fragment() {
	float edge_dist = min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y));
	float trim_mask = 1.0 - smoothstep(0.045, 0.07, edge_dist);
	float weave = 0.95 + 0.05 * sin(UV.x * 80.0) * sin(UV.y * 80.0);

	vec3 base = cloth_color * COLOR.rgb * weave;
	ALBEDO = mix(base, trim_color, trim_mask);
	ROUGHNESS = 0.78;
}
