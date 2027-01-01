extends Node3D
## Gerçekçi harita görüntüsü. Şekiller ve ışık haritaları önceden hazırlanır (tools/harita, assets/gercek/harita);
## çarpışma ve oynanış map_environment.gd / harbor.gd'de kalır. Sabit yüzeyler lamba ışığını haritadan alır
## (telefonda bedava), yalnız fener, silah alevi, polis lambası ve arama ışığı canlı hesaplanır.

const DIR := "res://assets/gercek/harita/"
const HACIM := preload("res://scripts/isik_hacmi.gd")
const LAYER := 2
const RANGE := 6.0
## Pişmiş lambaların gücü (harita ile canlı karşılıkları birlikte): sokak daha okunur, daha sıcak.
const LAMBA := 1.5
## Zeminler: yansıma panosu ve su birikintisi.
const GROUND := {"avlu": "avlu", "parke": "cadde", "asfalt": "cadde", "toprak": "avlu", "beton_zemin": "avlu"}

## Kaplama parlaklığı düzeltmesi.
const TON := {"esya2": 1.15, "bitki": 1.5, "kum": 2.1, "avlu": 0.72, "beton_zemin": 0.62, "celik": 2.2, "siyah_boya": 6.0, "kn_mavi": 1.25, "kn_yesil": 1.3}

const HEAD := """
shader_type spatial;
render_mode ambient_light_disabled, %s;
uniform sampler2D alb : source_color, %s, repeat_enable;
uniform sampler2D nor : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D orm : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D lm_a : filter_linear, repeat_disable;
uniform sampler2D lm_b : filter_linear, repeat_disable;
uniform sampler2D yon : filter_linear, repeat_disable;
uniform sampler2D pano : filter_linear_mipmap, repeat_enable;
uniform sampler2D gurultu : filter_linear_mipmap, repeat_enable;
uniform float guc = 1.5;
uniform float islak = 0.35;
uniform float yagmur = 0.0;
uniform vec3 ek_isik = vec3(0.0);
uniform float poz = 1.0;
uniform float gece = 2.2;
uniform float mavi = 0.6;
uniform float ay_guc = 0.34;
uniform float ton = 1.0;
uniform float close_detail = 0.0;
varying vec3 wp;
varying vec3 wn;
varying float ay;
const float R = 6.0;
// küp kökü kodlu ışık (karanlıkta yeterli basamak): B lambaları 6, A gök ve ateş 2 aralığında
vec3 ac(vec3 c) { return c * c * c * R; }
// Compatibility çizicisi ALBEDO ve EMISSION'ı sRGB bekler, dokuyu da sRGB verir; hesap doğrusal yapılır.
vec3 dogrusal(vec3 c) { return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878); }
vec3 kodla(vec3 c) { return max(1.055 * pow(max(c, vec3(0.0)), vec3(0.416666667)) - 0.055, vec3(0.0)); }
vec3 ac_a(vec3 c) {
	c = c * c * c * 2.0;
	float l = dot(c, vec3(0.3, 0.5, 0.2));
	// gök ışığının mavisi yumuşar, ateşin turuncusu kalır
	return mix(vec3(l), c, c.b > c.r ? mavi : 1.0) * (1.0 + (gece - 1.0) * min(l, 0.07) / max(l, 0.0001));
}
vec3 pano_al(vec3 d, float lod) {
	vec2 uv = vec2(atan(d.x, -d.z) * 0.15915494 + 0.5, acos(clamp(d.y, -1.0, 1.0)) * 0.31830989);
	return ac(textureLod(pano, uv, lod).rgb) * mix(0.22, 1.0, guc);
}
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}
"""
const LIGHT := """
void light() {
	float nl = max(dot(NORMAL, LIGHT), 0.0);
	float att = ATTENUATION;
	// ay: gölge maskesi pişmiştir, ışığı zemini karlı göstermeyecek kadar kısıktır
	if (LIGHT_IS_DIRECTIONAL) { att *= ay * ay_guc; }
	vec3 h = normalize(LIGHT + VIEW);
	float g = 1.0 - ROUGHNESS;
	float p = mix(6.0, 260.0, g * g);
	float s = pow(max(dot(NORMAL, h), 0.0), p) * (p + 8.0) * 0.04 * (0.05 + 0.25 * g);
	DIFFUSE_LIGHT += LIGHT_COLOR * nl * att * 0.31830989;
	SPECULAR_LIGHT += LIGHT_COLOR * nl * att * s * 0.31830989;
}
"""
const BODY := """
void fragment() {
	vec4 a = texture(alb, UV);
	vec3 m = texture(orm, UV).rgb;
	vec3 n = NORMAL;
#ifdef BITKI
	if (!FRONT_FACING) { n = -n; }
#endif
#ifdef KABARTMA
	vec3 t = texture(nor, UV).xyz * 2.0 - 1.0;
	t.z = sqrt(max(0.0, 1.0 - dot(t.xy, t.xy)));
	n = normalize(TANGENT * t.x + BINORMAL * t.y + NORMAL * t.z);
#endif
	float kaba = m.g;
	vec3 renk = dogrusal(a.rgb) * ton;
#ifdef DETAIL
	// Original micro-surface tone from the existing noise atlas, only close to camera.
	float dn = (texture(gurultu, wp.xz * 5.0 + vec2(wp.y*1.8, wp.y*3.1)).r - .5);
	float detail_fade = (1.0-smoothstep(5.,18.,length(wp-CAMERA_POSITION_WORLD)))*close_detail;
	renk *= 1.0 + dn*0.22*detail_fade;
	kaba = clamp(kaba+dn*0.10*detail_fade,.04,1.0);
#endif
	vec3 yn = wn;
#ifdef ZEMIN
	float g1 = texture(gurultu, wp.xz * 0.031).r;
	float g2 = texture(gurultu, wp.zx * 0.117 + 0.37).r;
	float g3 = texture(gurultu, wp.xz * 0.41).r;
	renk *= 0.72 + 0.42 * g1 + 0.22 * g2;
	float su = smoothstep(0.0, 0.10, g1 * 0.66 + g2 * 0.34 + g3 * 0.05 - (0.70 - 0.24 * islak));
	float nem = clamp(smoothstep(0.30, 0.62, g1 * 0.6 + g2 * 0.4) * (0.35 + islak), 0.0, 1.0);
	renk *= mix(1.0, 0.62, max(su, nem * 0.7));
	kaba = mix(mix(kaba, 0.46, nem * 0.75), 0.045, su);
	n = normalize(mix(n, NORMAL, su * 0.96));
#ifdef YAGMUR
	vec2 q = wp.xz * 2.6; vec2 hc = floor(q); vec2 fr = fract(q) - 0.5;
	float rs = fract(sin(dot(hc, vec2(12.98, 78.23))) * 43758.5);
	float tt = fract(TIME * 1.3 + rs); float dd = length(fr + (vec2(rs, fract(rs * 7.0)) - 0.5) * 0.5);
	// Yağmur halkaları uzakta tek piksellik beyaz parıltılara dönüşmesin.
	float fade_rain = 1.0 - smoothstep(3.5, 12.0, length(wp - CAMERA_POSITION_WORLD));
	float hal = sin((dd - tt * 0.45) * 60.0) * (1.0-smoothstep(0.0, 0.09, abs(dd - tt * 0.45))) * (1.0 - tt) * fade_rain;
	vec2 dir = normalize(fr + 0.0001) * hal * 0.35 * yagmur * max(su, 0.35 * nem);
	n = normalize(n + (VIEW_MATRIX * vec4(dir.x, 0.0, dir.y, 0.0)).xyz);
#endif
#endif
#ifdef DUVAR
	float k1 = texture(gurultu, vec2(wp.x + wp.z, wp.y * 0.6) * 0.09).r;
	float k2 = texture(gurultu, vec2((wp.x + wp.z) * 0.55, wp.y * 0.045)).r;
	float alt = smoothstep(1.5, 0.0, wp.y + (k1 - 0.5) * 1.2);
	renk *= 0.78 + 0.40 * k1;
	renk = mix(renk, renk * vec3(0.50, 0.45, 0.39), alt * 0.75);
	renk *= 1.0 - 0.45 * smoothstep(0.52, 0.78, k2) * (1.0 - abs(wn.y));
	kaba = mix(kaba, kaba * 0.72, islak * (1.0 - alt * 0.5));
#endif
#ifdef TEL
	renk *= 0.66;
#endif
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 refl = reflect(-v, nw);
	float par = 1.0 - kaba;
	vec3 isik; vec3 dogru = vec3(0.0, 1.0, 0.0); float odak = 0.0; vec3 b;
#ifdef HARITA
	vec4 la = texture(lm_a, UV2);
	vec3 taban = ac_a(la.rgb);
	// Kızıl alarm lambasının duvarı pembeye boyamaması için: ateşin turuncusuna dokunmaz.
	taban *= mix(1.0, 0.34, smoothstep(0.36, 0.2, taban.g / max(taban.r, 0.0001)));
	b = ac(texture(lm_b, UV2).rgb);
	ay = la.a;
	vec3 y = texture(yon, UV2).xyz * 2.0 - 1.0;
	odak = clamp(length(y), 0.0, 1.0);
	dogru = y / max(odak, 0.01);
	// düz yüzeyde tam 1: yön haritası yanılsa da duvar kararmaz
	float k = clamp(mix(1.0, (max(dot(nw, dogru), 0.0) + 0.2) / (max(dot(normalize(wn), dogru), 0.0) + 0.2), odak), 0.25, 2.2);
	isik = (taban + b * guc) * k;
#else
	vec3 ca = ac_a(COLOR.rgb);
	b = vec3(1.0, 0.80, 0.56) * COLOR.a * COLOR.a * COLOR.a * R;
	isik = ca + b * guc;
	isik *= 0.72 + 0.28 * clamp(1.0 + dot(nw - normalize(wn), normalize(vec3(0.3, 1.0, 0.2))) * 1.6, 0.0, 2.0);
	ay = 0.0;
#endif
	isik += ek_isik * (0.35 + 0.65 * max(nw.y, 0.0));
	// lambanın dibindeki duvar düz beyaza ya da düz sarıya kaçmasın
	isik /= 1.0 + 0.30 * max(max(isik.r, max(isik.g, isik.b)) - 0.9, 0.0);
	vec3 parla = vec3(0.0);
#ifdef CAM
	float cam = m.b;
	vec3 pen = b * guc * (0.10 + renk * 2.6);
	if (cam > 0.25 && abs(wn.y) < 0.5) {
		// camın arkasında oda: her pencerede ayrı perde, eşya ve lamba, bakış açısıyla kayar
		vec3 du = normalize(cross(vec3(0.0, 1.0, 0.0), wn));
		vec2 hp = vec2(dot(wp, du) / 3.1, wp.y / 3.3);
		vec2 oda = floor(hp); vec2 f = hp - oda;
		vec3 rs = fract(sin(vec3(dot(oda, vec2(12.98, 78.2)), dot(oda, vec2(39.3, 11.1)), dot(oda, vec2(73.1, 52.2)))) * 43758.5);
		vec3 rd = vec3(dot(-v, du) / 3.1, -v.y / 3.3, max(dot(-v, -wn), 0.05) / 3.8);
		vec2 tk2 = (step(vec2(0.0), rd.xy) - f) / (rd.xy + sign(rd.xy) * 0.0001 + 0.00001);
		float tz = 1.0 / rd.z; float th = min(min(tk2.x, tk2.y), tz);
		vec3 ic = vec3(f + rd.xy * th, rd.z * th);
		float duvar = tz <= th ? 0.85 : (tk2.y <= th ? (rd.y > 0.0 ? 1.25 : 0.34) : 0.58);
		float lamba = 1.0 / (0.35 + 3.2 * dot(ic - vec3(0.5, 0.92, 0.45), ic - vec3(0.5, 0.92, 0.45)));
		vec3 icr = mix(vec3(0.92, 0.84, 0.70), vec3(0.62, 0.74, 0.80), step(0.72, rs.y)) * duvar * lamba;
		float per = (rs.z < 0.62 ? 0.10 + 0.34 * rs.x : 0.0);
		float kumas = step(min(f.x, 1.0 - f.x), per);
		icr = mix(icr, mix(vec3(0.62, 0.42, 0.28), vec3(0.72, 0.68, 0.56), rs.y) * (0.72 + 0.28 * sin(f.x * 95.0)), kumas);
		if (rs.x > 0.84) { icr = vec3(0.66) * (0.35 + 0.65 * step(0.42, fract(wp.y * 11.0))); }
		pen = b * guc * icr * (0.35 + 0.75 * rs.y);
	}
	// parlak vitrin düz beyaza kaçmasın, içerisi seçilsin
	parla = pen * cam / (1.0 + 1.25 * max(max(pen.r, max(pen.g, pen.b)) - 0.62, 0.0));
	isik *= 1.0 - cam * 0.9;
#endif
#ifdef YAZI
	parla = renk * m.b * 2.3 * mix(1.0, min(guc, 1.0), step(0.5, m.r));
#endif
	float fr0 = 0.04 + 0.96 * pow(1.0 - max(dot(nw, v), 0.0), 5.0);
#ifdef ZEMIN
	// kutu izdüşümlü yansıma: birikintide karşı duvar ve lambalar yerinde görünür
	vec3 lo = kutu_a; vec3 hi = kutu_b;
	vec3 tm = max((lo - wp) / (refl + sign(refl) * 0.0001 + 0.00001), (hi - wp) / (refl + sign(refl) * 0.0001 + 0.00001));
	float tk = min(min(tm.x, tm.z), max(tm.y, 0.0));
	vec3 pd = normalize(wp + refl * max(tk, 0.5) - merkez);
	vec3 yans = pano_al(pd, kaba * 6.5);
	vec3 wet_gloss = yans * fr0 * par * par * (0.6 + 1.6 * su);
	parla += wet_gloss / (1.0 + 0.14 * max(wet_gloss.r, max(wet_gloss.g, wet_gloss.b)));
#else
	parla += pano_al(refl, 2.0 + kaba * 5.0) * fr0 * par * 0.55;
#endif
	float sp = pow(max(dot(refl, dogru), 0.0), mix(5.0, 90.0, par * par)) * odak;
	parla += isik * sp * par * par * 0.55;
#ifdef GOVDE
	// kişilerin gölgesi: baskın lamba yönünde yumuşak kapsül + ayak dibinde temas karartısı
	float golge = 1.0; float temas = 1.0;
	for (int i = 0; i < govde_n; i++) {
		vec4 g = govde[i];
		vec3 oa = wp - vec3(g.x, g.y + 0.22, g.z);
		if (dot(oa.xz, oa.xz) > 30.0) { continue; }
		float boy = max(g.w - 0.44, 0.02);
		float yk = max(length(oa) , 0.05);
		temas *= 1.0 - 0.62 * exp(-dot(oa.xz, oa.xz) * 7.5);
		float oad = dot(oa, dogru); float dba = dogru.y * boy; float bb = boy * boy; float ob = oa.y * boy;
		vec2 th = vec2(-oad * bb + dba * ob, ob - oad * dba) / max(bb - dba * dba, 0.0001);
		th.x = max(th.x, 0.02); th.y = clamp(th.y, 0.0, 1.0);
		vec3 pa = vec3(g.x, g.y + 0.22 + boy * th.y, g.z);
		float dd = length(pa - (wp + dogru * th.x)) - 0.17;
		float sg = clamp(5.5 * dd / th.x + 0.5, 0.0, 1.0);
		golge = min(golge, mix(sg * sg * (3.0 - 2.0 * sg), 1.0, smoothstep(2.6, 5.0, yk)));
	}
	float og = mix(1.0, golge, clamp(odak * 1.35, 0.0, 0.92)) * temas;
	isik *= og; renk *= mix(1.0, og, 0.35);
#endif
	ALBEDO = kodla(renk);
	NORMAL = n;
	ROUGHNESS = max(kaba, 0.06);
	SPECULAR = 0.4;
	EMISSION = kodla((renk * isik * m.r + parla) * poz);
#ifdef YAZI
	EMISSION = kodla((renk * isik + parla) * poz);
#endif
#ifdef TEL
	ALPHA = a.a;
#endif
#ifdef BITKI
	// uzakta incelip kaybolmasın: mip düzeyi arttıkça alfa güçlenir
	vec2 pk = UV * 2048.0; float mipd = max(0.0, 0.5 * log2(max(dot(dFdx(pk), dFdx(pk)), dot(dFdy(pk), dFdy(pk)))));
	ALPHA = a.a * (1.0 + mipd * 0.25);
	ALPHA_SCISSOR_THRESHOLD = 0.42;
#endif
#ifdef HACIM
	FOG = pus_al(CAMERA_POSITION_WORLD, wp);
#endif
//TANI
}
"""

## Denetim resimlerinde ara değerleri göstermek için (validate_shots.gd).
static var debug_code := ""

var map_name := "karakol"
var materials: Array[ShaderMaterial] = []
var hacim: Node
var _shaders := {}
var _noise: Texture2D
static var _shared_noise: Texture2D

func build(ad: String, wet: float, rain: bool) -> void:
	map_name = ad
	name = "GercekHarita"
	if HACIM.var_mi(ad):
		hacim = HACIM.new()
		if hacim.yukle(ad):
			add_child(hacim)
			hacim.kubbe()
		else:
			hacim.free()
			hacim = null
	var scene := (load(DIR + ad + ".glb") as PackedScene).instantiate() as Node3D
	add_child(scene)
	var cache := {}
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		mi.layers = 1 << (LAYER - 1)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		for s in range(mi.mesh.get_surface_count()):
			var key := mi.mesh.surface_get_material(s).resource_name
			if not cache.has(key):
				cache[key] = _material(key, wet, rain)
			mi.set_surface_override_material(s, cache[key])


## Menu-only asynchronous loading: gameplay build() remains unchanged.
## Keep the UI/event loop alive between texture/material batches on phones.
func build_staged(ad: String, wet: float, rain: bool) -> void:
	map_name = ad
	name = "GercekHarita"
	if HACIM.var_mi(ad):
		hacim = HACIM.new()
		if hacim.yukle(ad):
			add_child(hacim)
			hacim.kubbe()
		else:
			hacim.free()
			hacim = null
	await get_tree().process_frame
	var path := DIR + ad + ".glb"
	var err := ResourceLoader.load_threaded_request(path, "PackedScene", true)
	var status := ResourceLoader.load_threaded_get_status(path)
	if err == OK or status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		while status == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await get_tree().process_frame
			status = ResourceLoader.load_threaded_get_status(path)
	var packed: PackedScene
	if status == ResourceLoader.THREAD_LOAD_LOADED:
		packed = ResourceLoader.load_threaded_get(path) as PackedScene
	else:
		packed = load(path) as PackedScene
	if packed == null:
		return
	var scene := packed.instantiate() as Node3D
	add_child(scene)
	await get_tree().process_frame
	var cache := {}
	var batch_started := Time.get_ticks_msec()
	for node in scene.find_children("*", "MeshInstance3D", true, false):
		var mi := node as MeshInstance3D
		mi.layers = 1 << (LAYER - 1)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.gi_mode = GeometryInstance3D.GI_MODE_DISABLED
		for surface in range(mi.mesh.get_surface_count()):
			var key := mi.mesh.surface_get_material(surface).resource_name
			if not cache.has(key):
				cache[key] = _material(key, wet, rain)
			mi.set_surface_override_material(surface, cache[key])
			if Time.get_ticks_msec() - batch_started > 10:
				await get_tree().process_frame
				batch_started = Time.get_ticks_msec()

## Birbirinin aynısı olan dokular bir kez yüklenir (bellek ve APK boyu).
const ORTAK := {
	"bitki_alb": "leke_alb",
	"c_E_Trim_FLR_1_orm": "c_Concrete_FLR_1_orm",
	"c_E_Walls_FLR_1_orm": "c_Concrete_FLR_1_orm",
	"c_E_Walls_FLR_4_orm": "c_Concrete_FLR_1_orm",
	"c_Maskedstuff_1_orm": "c_Concrete_FLR_1_orm",
	"c_Material_2_alb": "c_E_Facade_Flr_1_alb",
	"c_Material_2_nor": "c_E_Facade_Flr_1_nor",
	"c_Material_2_orm": "c_Concrete_FLR_1_orm",
	"celik_nor": "beyaz_boya_nor",
	"celik_orm": "beyaz_boya_orm",
	"govde_boya_nor": "beyaz_boya_nor",
	"govde_boya_orm": "beyaz_boya_orm",
	"kn_kirmizi_nor": "kn_gri_nor",
	"kn_kirmizi_orm": "kn_gri_orm",
	"kn_mavi_nor": "kn_gri_nor",
	"kn_mavi_orm": "kn_gri_orm",
	"kn_yesil_nor": "kn_gri_nor",
	"kn_yesil_orm": "kn_gri_orm",
	"sari_boya_nor": "beyaz_boya_nor",
	"sari_boya_orm": "beyaz_boya_orm",
	"siyah_boya_nor": "beyaz_boya_nor",
	"siyah_boya_orm": "beyaz_boya_orm",
	"turuncu_boya_nor": "beyaz_boya_nor",
	"turuncu_boya_orm": "beyaz_boya_orm",
}

func _doku(kind: String, tur: String, uzanti := "jpg") -> Texture2D:
	var ad := kind + "_" + tur
	return _tex("%sdokular/%s.%s" % [DIR, ORTAK.get(ad, ad), uzanti])

func _tex(path: String) -> Texture2D:
	return load(path) as Texture2D if ResourceLoader.exists(path) else null

func _material(key: String, wet: float, rain: bool) -> ShaderMaterial:
	var baked := not key.ends_with("_vc")
	var kind := key.trim_suffix("_vc")
	var flags := ""
	var quality := preload("res://scripts/graphics_quality.gd").quality()
	if quality >= 1 and not kind in ["bitki", "leke", "yazi"]:
		flags += "#define DETAIL\n"
	var leaf := kind == "bitki"
	var see_through := kind.begins_with("tel") or kind == "leke"
	if baked:
		flags += "#define HARITA\n"
	var bump := _doku(kind, "nor")
	if bump != null and (quality > 0 or GROUND.has(kind)):
		flags += "#define KABARTMA\n"
	if GROUND.has(kind):
		flags += "#define ZEMIN\nuniform vec3 kutu_a;\nuniform vec3 kutu_b;\nuniform vec3 merkez;\n"
		if rain and quality > 0:
			flags += "#define YAGMUR\n"
	elif kind.begins_with("c_"):
		flags += "#define CAM\n"
	elif kind == "yazi":
		flags += "#define YAZI\n"
	elif leaf:
		flags += "#define BITKI\n"
	elif see_through:
		flags += "#define TEL\n"
	elif not kind in ["esya", "esya2", "kum", "kabuk"]:
		flags += "#define DUVAR\n"
	var ground := GROUND.has(kind)
	if hacim != null:
		flags += "#define HACIM\n" + HACIM.GLSL
		if ground:
			flags += "#define GOVDE\nuniform vec4 govde[%d];\nuniform int govde_n = 0;\n" % HACIM.GOVDE
	if not _shaders.has(flags):
		var sh := Shader.new()
		var mode := "cull_disabled, blend_mix, depth_draw_never, shadows_disabled" if see_through else ("cull_disabled" if leaf else "cull_back")
		# eğik görülen zemin dışında yön süzgeci gereksiz yük
		var filter := "filter_linear_mipmap_anisotropic" if GROUND.has(kind) else "filter_linear_mipmap"
		sh.code = (HEAD % [mode, filter]) + flags + BODY.replace("//TANI", debug_code) + LIGHT
		_shaders[flags] = sh
	var mat := ShaderMaterial.new()
	mat.shader = _shaders[flags]
	mat.set_shader_parameter("alb", _doku(kind, "alb", "png" if see_through or leaf else "jpg"))
	mat.set_shader_parameter("ton", TON.get(kind, 1.0))
	mat.set_shader_parameter("close_detail", [0.0,.82,1.0][quality])
	if bump != null:
		mat.set_shader_parameter("nor", bump)
	var orm := _doku(kind, "orm")
	if orm != null:
		mat.set_shader_parameter("orm", orm)
	if baked:
		mat.set_shader_parameter("lm_a", _tex(DIR + map_name + "_lmA.png"))
		mat.set_shader_parameter("lm_b", _tex(DIR + map_name + "_lmB.png"))
		mat.set_shader_parameter("yon", _tex(DIR + map_name + "_yon.png"))
	var pano: String = GROUND.get(kind, "avlu")
	if not ResourceLoader.exists("%s%s_pano_%s.png" % [DIR, map_name, pano]):
		pano = "avlu"
	mat.set_shader_parameter("pano", _tex("%s%s_pano_%s.png" % [DIR, map_name, pano]))
	mat.set_shader_parameter("gurultu", _tex(DIR + "dokular/gurultu.png"))
	mat.set_shader_parameter("islak", wet)
	mat.set_shader_parameter("yagmur", 1.0 if rain else 0.0)
	if GROUND.has(kind):
		var boxes: Dictionary = BOXES[map_name]
		var row: Array = boxes[pano]
		mat.set_shader_parameter("kutu_a", row[0])
		mat.set_shader_parameter("kutu_b", row[1])
		mat.set_shader_parameter("merkez", row[2])
	if hacim != null:
		mat.set_shader_parameter("gece", 1.55)
		mat.set_shader_parameter("mavi", 0.9)
		mat.set_shader_parameter("ay_guc", 0.0)
		hacim.bagla(mat, ground)
	materials.append(mat)
	return mat

const BOXES := {
	"karakol": {"avlu": [Vector3(-22, -0.05, -20), Vector3(22, 14, 12), Vector3(0, 1.8, -2)], "cadde": [Vector3(-48, -0.05, 12), Vector3(48, 20, 38), Vector3(0, 1.8, 24.5)]},
	"liman": {"avlu": [Vector3(-34, -0.05, -34), Vector3(34, 20, 38), Vector3(0, 1.8, 2)], "cadde": [Vector3(-34, -0.05, -34), Vector3(34, 20, 38), Vector3(0, 1.8, 2)]},
}

## Elektrik: haritadaki lambalar ve ışık hacmi birlikte.
func elektrik(on: bool) -> void:
	set_param("guc", LAMBA if on else 0.015)
	# Karartmada göz karanlığa alışır: gök ışığı biraz daha seçilir, yol okunur kalır.
	if hacim != null:
		set_param("gece", 1.55 if on else 2.4)
		hacim.elektrik(on)
	else:
		set_param("gece", 2.2 if on else 3.4)

var dawn_fill := Vector3.ZERO
var lightning := Vector3.ZERO

func pre_dawn(t: float) -> void:
	dawn_fill = Vector3(0.62, 0.50, 0.44) * t * t
	if hacim != null:
		hacim.safak_orani(t)
	ek_isik(lightning)

func ek_isik(renk: Vector3) -> void:
	lightning = renk
	var combined := dawn_fill + lightning
	set_param("ek_isik", combined)
	if hacim != null:
		hacim.ek_isik(combined)

func set_param(key: String, value: Variant) -> void:
	for m in materials:
		m.set_shader_parameter(key, value)

## Haritaya pişmiş lambaların, insanlar ve arabalar gibi hareketli nesneleri de aydınlatan canlı karşılıkları.
func lamps(parent: Node3D, limit := 26) -> Array[Light3D]:
	var out: Array[Light3D] = []
	if hacim != null:
		return out   # ışık hacmi var: canlı eş lamba gerekmez
	var rows: Array = JSON.parse_string(FileAccess.get_file_as_string(DIR + map_name + "_isik.json"))
	rows = rows.filter(func(r): return str(r.g) == "B" and float(r.e) >= 1.0)
	rows.sort_custom(func(a, b): return float(a.e) * float(a.r) > float(b.e) * float(b.r))
	for r in rows.slice(0, limit):
		var light: Light3D
		if str(r.t) == "spot":
			var spot := SpotLight3D.new()
			spot.spot_range = float(r.r)
			spot.spot_angle = float(r.a)
			spot.spot_attenuation = 2.0
			spot.spot_angle_attenuation = 1.0
			light = spot
		else:
			var omni := OmniLight3D.new()
			omni.omni_range = float(r.r)
			omni.omni_attenuation = 2.0
			light = omni
		light.light_color = Color(r.c[0], r.c[1], r.c[2])
		light.light_energy = float(r.e) * LAMBA
		light.position = Vector3(r.p[0], r.p[1], r.p[2])
		light.set_meta("pismis", true)
		light.light_cull_mask = 0xFFFFF & ~(1 << (LAYER - 1))
		parent.add_child(light)
		if r.d != null:
			var d := Vector3(r.d[0], r.d[1], r.d[2])
			light.basis = Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.99 else Vector3.RIGHT)
		out.append(light)
	return out

## Arama ışığının havadaki hüzmesi: kenarları ve ucu yumuşakça söner.
static var _beam_shader: Shader
static func beam_material() -> ShaderMaterial:
	if _beam_shader == null:
		_beam_shader = Shader.new()
		_beam_shader.code = """
shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
uniform vec3 renk = vec3(0.55, 0.65, 0.85);
uniform float guc = 0.15;
void fragment() {
	float kenar = pow(abs(dot(normalize(NORMAL), VIEW)), 1.8);
	float boy = clamp(UV.y * 2.0, 0.0, 1.0);
	ALBEDO = renk * guc * kenar * pow(1.0 - boy, 1.6);
	ALPHA = 1.0;
}
"""
	var mat := ShaderMaterial.new()
	mat.shader = _beam_shader
	return mat
