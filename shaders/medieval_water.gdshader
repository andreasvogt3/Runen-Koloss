shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec3 shallow_col : source_color = vec3(0.18, 0.46, 0.52);
uniform vec3 deep_col : source_color = vec3(0.08, 0.23, 0.31);
uniform vec3 foam_col : source_color = vec3(0.86, 0.92, 0.94);
uniform float flow_speed = 0.55;
uniform float ripple_scale = 0.45;

varying vec3 v_world_pos;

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

float ripple_height(vec2 xz, float time_val) {
	vec2 flow_uv1 = xz * ripple_scale + vec2(0.0, -time_val * 0.65);
	vec2 flow_uv2 = xz * (ripple_scale * 1.65) + vec2(time_val * 0.22, -time_val * 0.95);
	float r1 = noise2(flow_uv1 * 2.2 + vec2(sin(flow_uv1.y * 1.4) * 0.35, 0.0));
	float r2 = noise2(flow_uv2 * 2.8 + vec2(cos(flow_uv2.y * 1.8) * 0.30, 0.0));
	return (r1 + r2) * 0.5;
}

void vertex() {
	vec3 world_p = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float t = TIME * flow_speed;
	float wave_a = sin(world_p.x * 1.15 + world_p.z * 0.85 - t * 2.10);
	float wave_b = cos(world_p.x * 0.70 - world_p.z * 1.45 - t * 1.65);
	VERTEX.y += (wave_a * 0.55 + wave_b * 0.45) * 0.035;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float t = TIME * flow_speed;
	vec2 xz = v_world_pos.xz;

	vec2 flow_uv1 = xz * ripple_scale + vec2(0.0, -t * 0.65);
	vec2 flow_uv2 = xz * (ripple_scale * 1.65) + vec2(t * 0.22, -t * 0.95);
	float r1 = noise2(flow_uv1 * 2.2 + vec2(sin(flow_uv1.y * 1.4) * 0.35, 0.0));
	float r2 = noise2(flow_uv2 * 2.8 + vec2(cos(flow_uv2.y * 1.8) * 0.30, 0.0));
	float ripple_avg = (r1 + r2) * 0.5;
	float ripple_band = smoothstep(0.48, 0.78, ripple_avg);

	// Bank-edge foam near UV.x = 0.0..0.14 and 0.86..1.0
	float edge_dist = min(UV.x, 1.0 - UV.x);
	float bank_wobble = (r1 - 0.5) * 0.045;
	float bank_foam = 1.0 - smoothstep(0.02, 0.14, edge_dist + bank_wobble);
	float shore_shallow = 1.0 - smoothstep(0.0, 0.26, edge_dist);
	float foam = clamp(bank_foam * (0.58 + 0.52 * r2) + ripple_band * 0.14 * shore_shallow, 0.0, 1.0);

	// Deeper center tint blended toward shallow edges and sunlit ripples
	float center_depth = smoothstep(0.06, 0.42, edge_dist);
	vec3 water_col = mix(shallow_col, deep_col, center_depth);
	water_col = mix(water_col, shallow_col * 1.18, ripple_band * 0.24);
	water_col = mix(water_col, foam_col, foam);

	// Subtle sun sparkle highlights across ripples
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), 3.0);
	float sparkle_noise = noise2(xz * (ripple_scale * 5.2) + vec2(t * 0.40, -t * 1.30));
	float sparkle = pow(clamp(r1 * r2 * sparkle_noise * 2.15, 0.0, 1.0), 6.0) * (1.0 - foam * 0.75);

	ALBEDO = water_col + foam_col * (sparkle * 0.45 + fresnel * 0.08);
	ROUGHNESS = 0.14;
	SPECULAR = 0.65;
	METALLIC = 0.0;
	ALPHA = 0.90;

	// Gentle view-space ripple normal perturbation
	float eps = 0.16;
	float h0 = ripple_avg;
	float hx = ripple_height(xz + vec2(eps, 0.0), t);
	float hz = ripple_height(xz + vec2(0.0, eps), t);
	vec3 world_bump = vec3((h0 - hx) * 0.35, 0.0, (h0 - hz) * 0.35);
	vec3 view_bump = (VIEW_MATRIX * vec4(world_bump, 0.0)).xyz;
	NORMAL = normalize(NORMAL + view_bump);
}
