shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Sahte hacimsel ışık konisi (sokak lambası, fener). Silindir mesh: üst dar, alt geniş.
uniform vec3 color : source_color = vec3(1.0, 0.7, 0.4);
uniform float intensity = 0.22;
uniform float height = 6.0;
varying float vh;

void vertex() {
	vh = VERTEX.y;
}

void fragment() {
	float t = clamp(0.5 - vh / height, 0.0, 1.0);
	float fres = pow(abs(dot(NORMAL, VIEW)), 1.6);
	float dist = length(VERTEX);
	float near_fade = smoothstep(0.8, 3.5, dist) * (1.0 - smoothstep(24.0, 42.0, dist));
	float a = fres * pow(1.0 - t, 1.4) * smoothstep(0.0, 0.06, t) * near_fade;
	ALBEDO = color * intensity * a;
	ALPHA = a;
}
