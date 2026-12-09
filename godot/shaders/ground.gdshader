shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// RESET NIGHT zemini: ıslak asfalt + şerit, toprak, kaldırım taşı, ahşap döşeme, beton.
// Dünya koordinatıyla dokulanır; su birikintilerinde yağmur halkaları.
uniform int mode = 0; // 0 cadde + toprak, 1 kaldırım, 2 ahşap döşeme, 3 beton
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float road_z0 = -8.5;
uniform float road_z1 = -0.5;
uniform float wetness = 1.0;
uniform float puddles = 1.0;

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float nz(vec2 p) {
	return texture(noise_tex, p).r;
}

vec2 ripple(vec2 p, float t) {
	vec2 cell = floor(p);
	vec2 f = fract(p) - 0.5;
	float h = hash12(cell);
	vec2 off = vec2(hash12(cell + 7.1), hash12(cell + 3.3)) - 0.5;
	vec2 d = f - off * 0.5;
	float r = length(d) + 1e-4;
	float phase = fract(t * 0.85 + h);
	float ring = exp(-pow((r - phase * 0.42) * 26.0, 2.0)) * (1.0 - phase);
	return d / r * ring;
}

void fragment() {
	vec2 p = wpos.xz;
	float big = nz(p * 0.021);
	float mid = nz(p * 0.09 + vec2(0.37, 0.11));
	float fine = nz(p * 0.55 + vec2(0.71, 0.29));
	vec3 col = vec3(0.1);
	float rough = 0.85;
	float porous = 1.0;
	bool top = wnrm.y > 0.5;
	if (!top) {
		// kaldırım bordürü / yan yüzler
		col = vec3(0.2, 0.2, 0.195) * (0.75 + 0.35 * mid);
		rough = 0.6;
		porous = 0.0;
	} else if (mode == 0) {
		float road = step(road_z0, p.y) * step(p.y, road_z1);
		vec3 asphalt = vec3(0.046, 0.048, 0.053) * (0.72 + 0.5 * mid) * (0.88 + 0.24 * fine);
		float patch_mask = smoothstep(0.6, 0.62, nz(p * 0.045 + vec2(0.5, 0.2)));
		asphalt = mix(asphalt, asphalt * 0.62, patch_mask);
		float zc = (road_z0 + road_z1) * 0.5;
		float dash = step(0.5, fract(p.x / 5.0));
		float center = (1.0 - smoothstep(0.07, 0.09, abs(p.y - zc))) * dash;
		float edge = (1.0 - smoothstep(0.05, 0.07, abs(p.y - (road_z0 + 0.45))))
				+ (1.0 - smoothstep(0.05, 0.07, abs(p.y - (road_z1 - 0.45))));
		float worn = smoothstep(0.28, 0.62, nz(p * 0.33 + vec2(0.2, 0.6)));
		vec3 paint_col = center > 0.0 ? vec3(0.62, 0.47, 0.15) : vec3(0.6, 0.59, 0.55);
		asphalt = mix(asphalt, paint_col * 0.75, clamp(center + edge, 0.0, 1.0) * worn);
		float crack = 1.0 - smoothstep(0.0, 0.01, abs(nz(p * 0.11 + vec2(1.3, 0.4)) - 0.5));
		asphalt *= 1.0 - crack * 0.65 * road;
		vec3 dirt = mix(vec3(0.05, 0.041, 0.031), vec3(0.075, 0.068, 0.048), mid);
		float grass = smoothstep(0.52, 0.72, nz(p * 0.07 + vec2(2.0, 1.0))) * (0.6 + 0.4 * fine);
		dirt = mix(dirt, vec3(0.045, 0.055, 0.032), grass);
		col = mix(dirt, asphalt, road);
		rough = mix(0.9, 0.6, road);
		porous = mix(0.75, 1.0, road);
	} else if (mode == 1) {
		vec2 q = p / 0.42;
		q.x += step(1.0, mod(floor(q.y), 2.0)) * 0.5;
		vec2 f = fract(q);
		float edge_d = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
		float grout = 1.0 - smoothstep(0.025, 0.06, edge_d);
		float tone = hash12(floor(q));
		col = vec3(0.15, 0.147, 0.142) * (0.74 + 0.34 * tone) * (0.84 + 0.3 * mid);
		col = mix(col, vec3(0.035), grout * 0.85);
		rough = mix(0.68, 0.95, grout);
		porous = 0.55;
	} else if (mode == 2) {
		float w = p.y / 0.19;
		float plank = floor(w);
		float seam = 1.0 - smoothstep(0.02, 0.07, min(fract(w), 1.0 - fract(w)));
		float along = p.x / 1.9 + hash12(vec2(plank, 2.0)) * 7.0;
		float endseam = 1.0 - smoothstep(0.003, 0.012, min(fract(along), 1.0 - fract(along)));
		float grain = nz(vec2(p.x * 0.07, w * 0.5));
		col = vec3(0.19, 0.12, 0.075) * (0.7 + 0.4 * hash12(vec2(plank, 5.0))) * (0.78 + 0.4 * grain);
		col *= 1.0 - max(seam, endseam) * 0.7;
		rough = 0.55;
		porous = 0.0;
	} else {
		col = vec3(0.115, 0.115, 0.112) * (0.74 + 0.4 * mid) * (0.9 + 0.2 * fine);
		rough = 0.8;
		porous = 0.6;
	}
	float pm = smoothstep(0.55, 0.6, big * 0.72 + mid * 0.36) * puddles * porous;
	float wet = clamp(wetness * 0.7 * porous + pm, 0.0, 1.0);
	col *= mix(1.0, 0.58, wet);
	col = mix(col, vec3(0.01, 0.012, 0.016), pm * 0.85);
	rough = mix(rough, rough * 0.5, wetness * porous);
	rough = mix(rough, 0.035, pm);
	if (top) {
		vec2 rip = ripple(p * 2.3, TIME) * pm * 0.55;
		vec3 nrm = normalize(vec3(rip.x + (fine - 0.5) * (1.0 - pm) * 0.3, 1.0, rip.y + (mid - 0.5) * (1.0 - pm) * 0.3));
		NORMAL = normalize((VIEW_MATRIX * vec4(nrm, 0.0)).xyz);
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = mix(0.5, 0.75, pm);
}
