shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

// Tel örgü çit: dünya koordinatından elmas desen, uzakta kalınlaşan tel.
uniform vec3 wire_color : source_color = vec3(0.32, 0.33, 0.34);
varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float u = abs(wnrm.z) > abs(wnrm.x) ? wpos.x : wpos.z;
	vec2 q = vec2(u + wpos.y, u - wpos.y) / 0.085;
	vec2 fw = fwidth(q);
	vec2 f = min(fract(q), 1.0 - fract(q));
	float wx = 1.0 - smoothstep(0.0, max(0.07, fw.x * 1.1), f.x);
	float wy = 1.0 - smoothstep(0.0, max(0.07, fw.y * 1.1), f.y);
	float wire = max(wx, wy);
	float far_fade = 1.0 - smoothstep(0.35, 0.6, max(fw.x, fw.y));
	ALBEDO = wire_color;
	METALLIC = 0.6;
	ROUGHNESS = 0.45;
	ALPHA = wire * far_fade;
	ALPHA_SCISSOR_THRESHOLD = 0.5;
}
