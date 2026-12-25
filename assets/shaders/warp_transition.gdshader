shader_type canvas_item;

uniform vec2 center_uv = vec2(0.5, 0.5);
uniform float progress : hint_range(0.0, 1.0) = 0.0;
uniform float aspect_ratio = 1.77778;
uniform vec4 curtain_color : source_color = vec4(0.025, 0.022, 0.055, 1.0);
uniform vec4 rim_color : source_color = vec4(0.38, 0.88, 1.0, 1.0);
uniform float rim_width : hint_range(0.01, 0.25) = 0.075;

void fragment() {
	vec2 diff = UV - center_uv;
	vec2 aspect_diff = vec2(diff.x * aspect_ratio, diff.y);
	float dist = length(aspect_diff);
	float angle = atan(aspect_diff.y, aspect_diff.x);

	// Pixel-stepped spiral ripple along the portal curtain edge.
	float swirl_ripples = sin(angle * 6.0 - dist * 16.0 + TIME * 10.0) * 0.018;
	float max_r = length(vec2(aspect_ratio, 1.0)) * 0.88;
	float open_radius = mix(max_r + rim_width, -rim_width, progress);
	float warped_dist = dist + swirl_ripples * (1.0 - progress * 0.6);

	float outer_mask = smoothstep(open_radius - 0.015, open_radius + 0.025, warped_dist);
	float rim_band = (1.0 - smoothstep(open_radius, open_radius + rim_width, warped_dist))
		* smoothstep(max(-0.2, open_radius - rim_width * 0.65), open_radius, warped_dist);

	// Brief luminous center burst right as the iris pinches shut / bursts open.
	float center_flash = (1.0 - smoothstep(0.0, 0.28, dist)) * smoothstep(0.75, 0.96, progress) * (1.0 - smoothstep(0.96, 1.0, progress));

	vec3 final_rgb = mix(curtain_color.rgb, rim_color.rgb * 1.15, clamp(rim_band * 0.95, 0.0, 1.0));
	final_rgb = mix(final_rgb, vec3(0.94, 0.98, 1.0), clamp(center_flash + rim_band * 0.35, 0.0, 1.0));

	float final_alpha = clamp(max(outer_mask, rim_band * 0.9) + center_flash * 0.85, 0.0, 1.0);
	final_alpha = max(final_alpha, smoothstep(0.92, 1.0, progress));
	COLOR = vec4(final_rgb, curtain_color.a * final_alpha);
}
