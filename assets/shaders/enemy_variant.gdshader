shader_type canvas_item;

uniform vec4 variant_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float tint_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 status_tint : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float status_strength : hint_range(0.0, 1.0) = 0.0;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform float freeze_overlay : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV) * COLOR;
	if (tex.a <= 0.01) {
		discard;
	}

	float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	// Preserve dark pixel-art outlines while tinting midtones and highlights.
	float outline_mask = smoothstep(0.12, 0.32, lum);

	vec3 col = tex.rgb;
	col = mix(col, col * variant_tint.rgb * 1.25, tint_strength * outline_mask);
	col = mix(col, col * status_tint.rgb * 1.2, status_strength * outline_mask);

	if (freeze_overlay > 0.0) {
		vec3 ice_col = mix(col, vec3(0.55, 0.92, 1.0), 0.55);
		col = mix(col, ice_col, freeze_overlay * outline_mask);
	}

	col = mix(col, vec3(1.0, 1.0, 1.0), hit_flash);
	COLOR = vec4(col, tex.a);
}
