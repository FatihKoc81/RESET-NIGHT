shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;

// Prosedürel alev: dikey sabit billboard, yukarı kayan gürültü.
uniform sampler2D noise_tex : filter_linear, repeat_enable;
uniform float intensity = 2.6;
uniform float seed = 0.0;
uniform float speed = 1.0;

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
	float t = TIME * speed;
	float n1 = texture(noise_tex, vec2(uv.x * 0.7 + seed, uv.y * 0.55 + t * 0.85)).r;
	float n2 = texture(noise_tex, vec2(uv.x * 1.6 - seed * 1.7, uv.y * 1.2 + t * 1.65)).r;
	float n = n1 * 0.62 + n2 * 0.38;
	float width = (1.0 - h) * 0.4 + 0.05;
	float dx = abs(uv.x - 0.5 + (n - 0.5) * 0.3 * h);
	float shape = 1.0 - smoothstep(width * 0.35, width, dx);
	float body = shape * (1.0 - smoothstep(0.2, 1.0, h + (n - 0.5) * 0.75)) * smoothstep(0.0, 0.1, h);
	// Yukarıda kopan alev dilleri.
	float tongues = smoothstep(0.3, 0.72, n2 * 1.2 + (1.0 - h) * 0.5);
	body *= mix(1.0, tongues, smoothstep(0.12, 0.55, h));
	body = clamp(body * 1.6, 0.0, 1.0);
	vec3 c = mix(vec3(0.8, 0.12, 0.01), vec3(1.0, 0.45, 0.08), smoothstep(0.2, 0.7, body));
	c = mix(c, vec3(1.0, 0.74, 0.36), smoothstep(0.82, 1.0, body));
	ALBEDO = c * body * intensity;
	ALPHA = body;
}
