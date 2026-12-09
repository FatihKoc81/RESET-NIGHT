shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

// RESET NIGHT bina cephesi: tuğla/sıva, kir ve yağmur izleri, rastgele pencereler
// (sıcak ışık, titreyen TV, tahta çakılmış, kırık, karanlık cam). Çatı koyu zift.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float floor_h = 3.1;
uniform float win_spacing = 2.7;
uniform float lit_chance = 0.13;
uniform float board_chance = 0.28;
instance uniform float seed = 0.0;
instance uniform vec3 wall_color : source_color = vec3(0.3, 0.26, 0.23);
instance uniform float shop_floor = 4.2;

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

void fragment() {
	vec3 col;
	float rough = 0.9;
	vec3 emit = vec3(0.0);
	if (wnrm.y > 0.6) {
		float g = texture(noise_tex, wpos.xz * 0.27).r;
		col = vec3(0.032, 0.033, 0.037) * (0.7 + 0.5 * g);
		rough = 0.55;
	} else {
		float u = abs(wnrm.z) > abs(wnrm.x) ? wpos.x : wpos.z;
		float y = wpos.y;
		float g1 = texture(noise_tex, vec2(u, y) * 0.045 + seed).r;
		float g2 = texture(noise_tex, vec2(u, y) * 0.55 + seed * 3.0).r;
		vec2 b = vec2(u / 0.24, y / 0.075);
		b.x += step(1.0, mod(floor(b.y), 2.0)) * 0.5;
		vec2 bf = fract(b);
		float mortar = 1.0 - smoothstep(0.03, 0.09, min(min(bf.x, 1.0 - bf.x) * 0.31, min(bf.y, 1.0 - bf.y)));
		float plaster = smoothstep(0.47, 0.53, g1);
		vec3 brick = wall_color * (0.72 + 0.5 * hash12(floor(b) + seed));
		brick = mix(brick, brick * 0.42, mortar);
		vec3 plast = mix(wall_color * 1.2, vec3(0.3, 0.29, 0.27), 0.45) * (0.84 + 0.26 * g2);
		col = mix(brick, plast, plaster);
		float streak = texture(noise_tex, vec2(u * 0.33 + seed, y * 0.018)).r;
		col *= 0.6 + 0.4 * smoothstep(0.0, 7.0, y);
		col *= 1.0 - 0.38 * smoothstep(0.5, 0.82, streak);
		if (y > shop_floor) {
			float fy = (y - shop_floor) / floor_h;
			float fl = floor(fy);
			float ly = fract(fy) * floor_h;
			float cx = u / win_spacing;
			float ci = floor(cx);
			float lx = (fract(cx) - 0.5) * win_spacing;
			float sill = step(abs(lx), 0.76) * step(0.6, ly) * step(ly, 0.74);
			col = mix(col, vec3(0.2, 0.19, 0.18), sill);
			if (abs(lx) < 0.62 && ly > 0.74 && ly < 2.34) {
				float r = hash12(vec2(ci, fl) + seed * 13.7);
				float r2 = hash12(vec2(ci * 3.1, fl * 1.7) + seed);
				vec2 wuv = vec2((lx + 0.62) / 1.24, (ly - 0.74) / 1.6);
				float mull = 1.0 - step(0.03, abs(wuv.x - 0.5));
				float frame = max(mull, 1.0 - step(0.035, min(min(wuv.x, 1.0 - wuv.x), min(wuv.y, 1.0 - wuv.y))));
				if (r < lit_chance) {
					float curtain = smoothstep(0.28, 0.3, abs(wuv.x - 0.5));
					vec3 warm = mix(vec3(1.0, 0.58, 0.26), vec3(0.95, 0.72, 0.45), r2);
					emit = warm * (1.5 - curtain * 0.9) * (0.7 + 0.3 * g2) * (1.0 - frame);
					col = vec3(0.04);
				} else if (r < lit_chance + 0.045) {
					float flick = 0.55 + 0.45 * sin(TIME * (6.0 + r2 * 9.0)) * sin(TIME * 2.3 + r2 * 20.0);
					emit = vec3(0.3, 0.5, 1.0) * 0.8 * flick * (1.0 - frame);
					col = vec3(0.03);
				} else if (r < lit_chance + 0.045 + board_chance) {
					float rows = wuv.y * 4.0;
					float plank = fract(rows + r2 * 0.3);
					float gap = 1.0 - step(0.07, plank) * step(plank, 0.93);
					vec3 wood = vec3(0.19, 0.13, 0.085) * (0.66 + 0.45 * hash12(vec2(floor(rows), ci + fl))) * (0.8 + 0.3 * g2);
					col = mix(wood, vec3(0.008), gap);
					rough = 0.85;
					frame = 0.0;
				} else if (r < 0.55) {
					col = vec3(0.004);
					rough = 1.0;
				} else {
					col = vec3(0.016, 0.019, 0.024);
					rough = 0.07;
					emit = vec3(0.012, 0.016, 0.026) * (1.0 - wuv.y);
				}
				col = mix(col, vec3(0.075, 0.07, 0.066), frame);
			}
		} else {
			col *= 0.78;
		}
		rough = mix(rough * 0.75, rough, smoothstep(0.0, 1.6, y));
	}
	ALBEDO = col;
	ROUGHNESS = rough;
	EMISSION = emit;
}
