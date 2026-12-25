shader_type canvas_item;

uniform float warp_progress : hint_range(0.0, 1.0) = 0.0;
uniform float energy_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 warp_color : source_color = vec4(0.32, 0.90, 1.0, 1.0);
uniform vec4 core_color : source_color = vec4(0.94, 0.99, 1.0, 1.0);
uniform float swirl_strength : hint_range(-4.0, 4.0) = 0.0;
uniform float beam_mode : hint_range(0.0, 1.0) = 1.0;
uniform float pixel_density = 40.0;

float hash12(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

void fragment() {
	vec2 uv = UV;
	if (abs(swirl_strength) > 0.001) {
		float row = floor(uv.y * pixel_density) / pixel_density;
		float wave = sin(row * 22.0 + TIME * 28.0) * 0.035 * swirl_strength;
		uv.x = clamp(uv.x + wave, 0.0, 1.0);
	}

	vec4 tex = texture(TEXTURE, uv) * COLOR;
	if (tex.a <= 0.01) {
		discard;
	}

	vec2 cell = floor(uv * pixel_density);
	float cell_noise = hash12(cell);
	float col_noise = hash12(vec2(cell.x, 7.3));

	float threshold = mix(
		// Portal vortex dissolve: radiates inward/outward with quantized sparkles.
		clamp(length(uv - vec2(0.5)) * 1.15 + cell_noise * 0.48, 0.0, 1.0),
		// Circle beam dissolve: peels vertically in crisp pixel columns.
		clamp((1.0 - uv.y) * 0.45 + col_noise * 0.35 + cell_noise * 0.25, 0.0, 1.0),
		beam_mode
	);

	float dissolve_edge = warp_progress * 1.18;
	if (threshold < dissolve_edge - 0.14) {
		discard;
	}

	float edge_glow = 0.0;
	if (warp_progress > 0.001 && threshold < dissolve_edge) {
		edge_glow = 1.0;
	}

	float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	float flash_core = smoothstep(0.35, 1.0, energy_flash);
	vec3 energy_rgb = mix(warp_color.rgb * (0.75 + 0.65 * lum), core_color.rgb, flash_core);
	vec3 col = mix(tex.rgb, energy_rgb, clamp(energy_flash * 1.15, 0.0, 1.0));
	col = mix(col, core_color.rgb * 1.3, edge_glow);

	float alpha = tex.a * (1.0 - smoothstep(0.86, 1.0, warp_progress));
	COLOR = vec4(col, alpha);
}
