shader_type canvas_item;

uniform vec2 center_uv = vec2(0.5, 0.5);
uniform float radius : hint_range(0.0, 2.0) = 0.06;
uniform float softness : hint_range(0.0, 0.25) = 0.035;
uniform float aspect_ratio = 2.36667;
uniform vec4 overlay_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);

void fragment() {
	vec2 diff = UV - center_uv;
	diff.x *= aspect_ratio;
	float dist = length(diff);
	float alpha = smoothstep(max(0.0, radius - softness), radius + softness, dist);
	COLOR = vec4(overlay_color.rgb, overlay_color.a * alpha);
}
