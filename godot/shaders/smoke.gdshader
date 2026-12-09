shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

// Duman sütunu: dikey sabit billboard, yavaşça yükselen koyu gürültü; tabanda ateş yansıması.
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform vec3 color : source_color = vec3(0.07, 0.07, 0.075);
uniform vec3 glow : source_color = vec3(0.55, 0.22, 0.06);
uniform float density = 0.75;
uniform float seed = 0.0;

void vertex() {
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(
			vec4(normalize(cross(vec3(0.0, 1.0, 0.0), INV_VIEW_MATRIX[2].xyz)), 0.0),
			vec4(0.0, 1.0, 0.0, 0.0),
			vec4(normalize(cross(INV_VIEW_MATRIX[0].xyz, vec3(0.0, 1.0, 0.0))), 0.0),
			MODEL_MATRIX[3]);
	MODELVIEW_MATRIX = MODELVIEW_MATRIX * mat4(
			vec4(length(MODEL_MATRIX[0].xyz), 0.0, 0.0, 0.0),
			vec4(0.0, length(MODEL_MATRIX[1].xyz), 0.0, 0.0),
			vec4(0.0, 0.0, length(MODEL_MATRIX[2].xyz), 0.0),
			vec4(0.0, 0.0, 0.0, 1.0));
	MODELVIEW_NORMAL_MATRIX = mat3(MODELVIEW_MATRIX);
}

void fragment() {
	vec2 uv = UV;
	float h = 1.0 - uv.y;
	float t = TIME * 0.12;
	float drift = h * h * 0.35;
	float n1 = texture(noise_tex, vec2(uv.x * 0.6 + seed + drift, uv.y * 0.5 + t)).r;
	float n2 = texture(noise_tex, vec2(uv.x * 1.3 - seed + drift * 1.5, uv.y * 1.1 + t * 1.8)).r;
	float n = n1 * 0.6 + n2 * 0.4;
	float width = 0.12 + h * 0.36;
	float dx = abs(uv.x - 0.5 - drift + (n - 0.5) * 0.3);
	float a = (1.0 - smoothstep(width * 0.3, width, dx)) * smoothstep(0.0, 0.12, h) * (1.0 - smoothstep(0.55, 1.0, h));
	a *= smoothstep(0.25, 0.75, n) * density;
	ALBEDO = mix(color, glow, (1.0 - smoothstep(0.0, 0.3, h)) * 0.7);
	ALPHA = clamp(a, 0.0, 1.0);
}
