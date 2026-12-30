shader_type canvas_item;

// Trims the outer 1px of overly thick (2px+) pitch-black borders on 1:1 landmark sprites
// and softens the remaining 1px outline so landmarks blend naturally with walls & props.
uniform float outline_lum_threshold : hint_range(0.05, 0.30) = 0.14;
uniform vec4 soft_outline_color : source_color = vec4(0.10, 0.11, 0.16, 1.0);
uniform float soften_strength : hint_range(0.0, 1.0) = 0.45;

void fragment() {
	vec4 tex = texture(TEXTURE, UV) * COLOR;
	if (tex.a <= 0.01) {
		discard;
	}

	float lum = dot(tex.rgb, vec3(0.299, 0.587, 0.114));
	if (lum < outline_lum_threshold) {
		vec2 px = TEXTURE_PIXEL_SIZE;
		vec4 n = texture(TEXTURE, UV + vec2(0.0, -px.y));
		vec4 s = texture(TEXTURE, UV + vec2(0.0, px.y));
		vec4 w = texture(TEXTURE, UV + vec2(-px.x, 0.0));
		vec4 e = texture(TEXTURE, UV + vec2(px.x, 0.0));

		float min_a = min(min(n.a, s.a), min(w.a, e.a));
		if (min_a < 0.5) {
			float ln = n.a > 0.5 ? dot(n.rgb, vec3(0.299, 0.587, 0.114)) : 0.0;
			float ls = s.a > 0.5 ? dot(s.rgb, vec3(0.299, 0.587, 0.114)) : 0.0;
			float lw = w.a > 0.5 ? dot(w.rgb, vec3(0.299, 0.587, 0.114)) : 0.0;
			float le = e.a > 0.5 ? dot(e.rgb, vec3(0.299, 0.587, 0.114)) : 0.0;
			float max_rock_lum = max(max(ln, ls), max(lw, le));
			// Discard only the outermost 1px when it does not touch any interior rock pixel.
			if (max_rock_lum < outline_lum_threshold) {
				discard;
			}
			tex.rgb = mix(tex.rgb, soft_outline_color.rgb, soften_strength);
			tex.a *= 0.92;
		}
	}

	COLOR = tex;
}
