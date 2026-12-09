shader_type sky;

// Kapalı gece göğü: tepede neredeyse siyah, ufukta şehir yangınlarının turuncu pusu.
uniform vec3 top_color : source_color = vec3(0.006, 0.008, 0.014);
uniform vec3 horizon_color : source_color = vec3(0.06, 0.062, 0.072);
uniform vec3 glow_color : source_color = vec3(0.32, 0.13, 0.05);
uniform sampler2D noise_tex : filter_linear, repeat_enable;

void sky() {
	float y = EYEDIR.y;
	vec3 c = mix(horizon_color, top_color, smoothstep(-0.02, 0.45, y));
	float side = 0.6 + 0.4 * sin(atan(EYEDIR.x, EYEDIR.z) * 2.0 + 0.7);
	c += glow_color * exp(-max(y, 0.0) * 8.0) * side * 0.7;
	if (y > 0.0) {
		vec2 cp = EYEDIR.xz / (y + 0.15) * 0.25 + vec2(TIME * 0.002, 0.0);
		float cl = texture(noise_tex, cp).r;
		c += vec3(0.05, 0.035, 0.03) * smoothstep(0.45, 0.8, cl) * (1.0 - smoothstep(0.0, 0.6, y));
	}
	COLOR = c;
}
