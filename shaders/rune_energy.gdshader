shader_type spatial;
render_mode blend_mix, cull_back, specular_schlick_ggx;

uniform vec3 core_color : source_color = vec3(0.14, 0.56, 0.92);
uniform vec3 rim_color : source_color = vec3(0.54, 0.94, 1.0);
uniform float pulse_speed = 2.6;
uniform float emission_power = 2.6;
uniform float fresnel_power = 2.4;

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), fresnel_power);

	// Scrolling procedural rune bands + geometric glyph notches
	float scroll_v = UV.y * 6.0 - TIME * pulse_speed * 0.45;
	float band = smoothstep(0.62, 0.88, sin(scroll_v * 6.2831853) * 0.5 + 0.5);
	float glyph_cell = sin((UV.x * 14.0 + floor(scroll_v) * 1.7) * 3.1415926) * cos((UV.y * 18.0 - TIME * pulse_speed * 0.35) * 3.1415926);
	float rune_pattern = clamp(band * smoothstep(0.15, 0.65, abs(glyph_cell)), 0.0, 1.0);

	float pulse = 0.78 + 0.22 * sin(TIME * pulse_speed + UV.y * 4.0);
	float glow_mask = clamp(fresnel * 1.15 + rune_pattern * 0.75, 0.0, 1.0);

	vec3 surface_color = mix(core_color, rim_color, glow_mask);
	ALBEDO = surface_color * 0.45;
	EMISSION = surface_color * (0.45 + glow_mask * 0.9) * pulse * emission_power;
	METALLIC = 0.15;
	ROUGHNESS = 0.22;
}
