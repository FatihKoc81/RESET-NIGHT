shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

// RESET NIGHT karakter/eşya gölgelendiricisi.
// Köşe rengi: rgb = sRGB renk; a = malzeme kodu
//   0.00-0.49 kumaş/deri (pürüzlülük = a * 2), 0.50-0.99 metal (pürüzlülük = (a - 0.5) / 0.49), 1.0 ışık saçan.
uniform float grain = 0.16;
uniform float grime = 0.24;
uniform float rim_strength = 0.35;
uniform float flash = 0.0;
uniform float wet = 0.0;
uniform vec3 flash_color : source_color = vec3(0.95, 0.15, 0.1);

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash12(i), hash12(i + vec2(1.0, 0.0)), u.x),
			mix(hash12(i + vec2(0.0, 1.0)), hash12(i + vec2(1.0, 1.0)), u.x), u.y);
}

void fragment() {
	float code = COLOR.a;
	float lit = step(0.995, code);
	float metal = step(0.5, code) * (1.0 - lit);
	float rough = mix(code * 2.0, (code - 0.5) / 0.49, metal);
	vec3 srgb = COLOR.rgb;
	vec3 base = mix(srgb / 12.92, pow((srgb + 0.055) / 1.055, vec3(2.4)), step(0.04045, srgb));
	float fine = vnoise(UV * vec2(70.0, 120.0));
	float big = vnoise(UV * vec2(5.0, 7.0) + vec2(17.0, 3.0));
	float matte = 1.0 - lit;
	base *= 1.0 - grain * fine * matte;
	base *= 1.0 - grime * smoothstep(0.55, 1.0, big) * matte;
	ALBEDO = base;
	METALLIC = metal * 0.85;
	vec3 wn = (INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
	float wet_k = wet * (0.55 + 0.45 * clamp(wn.y, 0.0, 1.0)) * matte;
	ALBEDO *= 1.0 - 0.3 * wet_k;
	ROUGHNESS = clamp((rough + (fine - 0.5) * 0.16) * (1.0 - 0.55 * wet_k), 0.05, 1.0);
	SPECULAR = 0.5;
	RIM = rim_strength * (1.0 - metal);
	RIM_TINT = 0.45;
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = base * lit * 5.0 + vec3(0.018, 0.026, 0.045) * fres * matte + flash_color * flash;
}
