shader_type canvas_item;

uniform vec4 backdrop_color : source_color = vec4(0.01, 0.012, 0.032, 1.0);
uniform vec4 spotlight_color : source_color = vec4(1.0, 0.90, 0.62, 1.0);
uniform vec2 center_uv = vec2(0.5, 0.44);
uniform float spotlight_radius : hint_range(0.0, 1.0) = 0.26;
uniform float spotlight_softness : hint_range(0.01, 0.5) = 0.16;
uniform float spotlight_intensity : hint_range(0.0, 1.5) = 0.95;
uniform float cone_spread : hint_range(0.05, 0.8) = 0.23;
uniform float aspect_ratio = 2.366;
uniform float min_spotlight_alpha : hint_range(0.0, 1.0) = 1.0;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

void fragment() {
	vec2 delta = UV - center_uv;
	vec2 corrected = vec2(delta.x * aspect_ratio, delta.y);
	float dist = length(corrected);

	// Radial spotlight pool around the centered subject
	float pool = 1.0 - smoothstep(spotlight_radius * 0.45, spotlight_radius + spotlight_softness, dist);

	// Overhead theatrical cone beam from top-center down to the subject
	float top_t = clamp(UV.y / max(0.001, center_uv.y + 0.14), 0.0, 1.0);
	float half_width = mix(0.03, cone_spread, top_t);
	float x_dist = abs(UV.x - center_uv.x);
	float cone = (1.0 - smoothstep(half_width * 0.45, half_width, x_dist)) * (1.0 - smoothstep(center_uv.y + 0.05, center_uv.y + 0.28, UV.y));

	// Gentle vertical shimmer & dust motes inside the beam
	float shimmer = 0.92 + 0.08 * sin(TIME * 2.4 + UV.y * 8.0);
	vec2 mote_uv = floor(UV * vec2(160.0, 90.0) + vec2(0.0, -TIME * 4.5));
	float mote = step(0.992, hash(mote_uv)) * 0.35;

	float light = clamp(max(pool * 0.95, cone * 0.55) * shimmer + mote * cone, 0.0, 1.0) * spotlight_intensity;
	vec3 rgb = mix(backdrop_color.rgb, spotlight_color.rgb * 0.42, light);
	float alpha = mix(backdrop_color.a, backdrop_color.a * min_spotlight_alpha, light);
	COLOR = vec4(rgb, alpha);
}
