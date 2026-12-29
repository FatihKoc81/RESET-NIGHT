extends Node3D
## Haritanın ışık hacmi (tools/harita/prob.py): her noktada gelen ışığın yönü ve rengi önceden hesaplanır.
## İnsan, araç ve silahlar bundan ışık alır (canlı lamba gerekmez), havadaki pus lambaların rengini taşır,
## kişilerin yere düşen gölgesi haritadaki baskın ışık yönüne göre zeminde hesaplanır.

const DIR := "res://assets/gercek/harita/"
## Pus: metre başına yoğunluk, saçılma gücü ve gökten gelen taban rengi.
const PUS := 0.013
const PUS_ALB := 0.46
const PUS_TABAN := Vector3(0.0045, 0.0068, 0.0135)
const GOVDE := 8

const GLSL := """
uniform sampler3D hacim_p : filter_linear, repeat_disable;
uniform vec4 hac_yer = vec4(-36.0, -36.0, 0.0139, 0.0132);
uniform vec4 hac_kat = vec4(0.98, 0.98, 0.875, 0.0833);
uniform float pus_guc = 0.013;
uniform float pus_alb = 0.46;
uniform vec3 pus_taban = vec3(0.0045, 0.0068, 0.0135);
vec3 hac_uv(vec3 p) {
	vec3 q = clamp(vec3((p.x - hac_yer.x) * hac_yer.z, (p.z - hac_yer.y) * hac_yer.w, 0.0), vec3(0.0), vec3(1.0));
	q.z = sqrt(clamp((p.y + 0.05) * hac_kat.w, 0.0, 1.0));
	return q * hac_kat.xyz + (vec3(1.0) - hac_kat.xyz) * 0.5;
}
const float PUS_ARA[6] = { 0.0, 3.5, 9.0, 18.0, 33.0, 60.0 };
// tek saçılma: sabit aralıklarda örnek; dönüş = (renk, örtme)
vec4 pus_al(vec3 goz, vec3 p) {
	vec3 d = p - goz;
	float uzak = length(d);
	d /= max(uzak, 0.001);
	float T = 1.0;
	vec3 sac = vec3(0.0);
	for (int i = 0; i < 5; i++) {
		float w = min(uzak, PUS_ARA[i + 1]) - PUS_ARA[i];
		if (w <= 0.0) { break; }
		vec3 q = goz + d * (PUS_ARA[i] + PUS_ARA[i + 1]) * 0.5;
		float k = exp(-pus_guc * exp(-max(q.y, 0.0) * 0.0625) * w);
		sac += T * (1.0 - k) * (textureLod(hacim_p, hac_uv(q), 0.0).rgb * pus_alb + pus_taban);
		T *= k;
	}
	return vec4(sac / max(1.0 - T, 0.0001), 1.0 - T);
}
// kişi, araç ve silah köşeleri için ucuz hâli: iki örnek yeter
vec4 pus_kisa(vec3 goz, vec3 p) {
	vec3 d = p - goz;
	float k = exp(-pus_guc * exp(-max(goz.y + p.y, 0.0) * 0.03125) * length(d));
	vec3 r = textureLod(hacim_p, hac_uv(goz + d * 0.28), 0.0).rgb + textureLod(hacim_p, hac_uv(goz + d * 0.76), 0.0).rgb;
	return vec4(r * 0.5 * pus_alb + pus_taban, 1.0 - k);
}
"""

## Havada savrulan kül ve kıvılcım: kameranın çevresinde dolaşan küçük lekeler, tek çizim. Rengini bulunduğu yerin ışığından alır.
const KUL := """
shader_type spatial;
render_mode unshaded, skip_vertex_transform, cull_disabled, blend_mix, depth_draw_never, shadows_disabled, fog_disabled;
%s
varying vec4 kul_renk;
void vertex() {
	vec4 r = INSTANCE_CUSTOM;
	bool kor = r.w > 0.86;
	vec3 kutu = vec3(15.0, 6.5, 15.0);
	float t = TIME;
	vec3 yol = vec3(r.x, r.y, r.z) * kutu + vec3(0.42 + 0.3 * r.w, kor ? 0.34 : -0.16 - 0.14 * r.x, 0.16 - 0.3 * r.z) * t;
	yol += vec3(sin(t * (0.7 + r.y) + r.x * 40.0), 0.4 * sin(t * 1.1 + r.z * 30.0), cos(t * (0.6 + r.x) + r.y * 50.0)) * 0.28;
	vec3 goz = CAMERA_POSITION_WORLD;
	vec3 ileri = -INV_VIEW_MATRIX[2].xyz;
	vec3 orta = goz + ileri * 5.0;
	vec3 wp = mod(yol - orta + kutu * 0.5, kutu) - kutu * 0.5 + orta;
	vec3 vp = (VIEW_MATRIX * vec4(wp, 1.0)).xyz;
	float a = t * (1.2 + 2.6 * r.y) + r.x * 6.28;
	float boy = (kor ? 0.011 : 0.014 + 0.016 * r.z);
	vec2 q = vec2(VERTEX.x * (0.35 + 0.65 * abs(sin(a * 0.7))), VERTEX.y) * boy;
	vp.xy += vec2(q.x * cos(a) - q.y * sin(a), q.x * sin(a) + q.y * cos(a));
	VERTEX = vp;
	vec3 isik = min(textureLod(hacim_p, hac_uv(wp), 0.0).rgb * 1.5 + pus_taban * 5.0, vec3(0.7));
	vec3 ton = kor ? vec3(2.6, 0.75, 0.14) * (0.65 + 0.35 * sin(t * 9.0 + r.x * 60.0)) : isik;
	float uz = -vp.z;
	float sey = smoothstep(0.7, 1.6, uz) * (1.0 - smoothstep(8.0, 12.0, uz)) * step(0.05, wp.y) * (kor ? 0.9 : 0.62);
	kul_renk = vec4(ton, sey);
}
void fragment() {
	float d = length(UV - 0.5) * 2.0;
	ALBEDO = max(1.055 * pow(max(kul_renk.rgb, vec3(0.0)), vec3(0.416666667)) - 0.055, vec3(0.0));
	ALPHA = kul_renk.a * (1.0 - smoothstep(0.55, 1.0, d));
}
"""

const KISI := """
shader_type spatial;
render_mode ambient_light_disabled, %s;
uniform vec4 renk : source_color = vec4(1.0);
uniform sampler2D alb : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D nor : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D orm : hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D isl : source_color, hint_default_white, filter_linear_mipmap, repeat_enable;
uniform sampler2D pano : filter_linear_mipmap, repeat_enable;
uniform sampler3D hacim_0 : filter_linear, repeat_disable;
uniform sampler3D hacim_1 : filter_linear, repeat_disable;
uniform sampler3D hacim_2 : filter_linear, repeat_disable;
uniform float kabalik = 1.0;
uniform float metal = 0.0;
uniform vec3 isima : source_color = vec3(0.0);
uniform float isima_guc = 0.0;
uniform float kesim = 0.5;
uniform vec2 olcek = vec2(1.0);
uniform vec3 ek_isik = vec3(0.0);
uniform float kenar_guc = 1.0;
varying vec3 wp;
varying vec4 pus;
%s
vec3 dogrusal(vec3 c) { return c * (c * (c * 0.305306011 + 0.682171111) + 0.012522878); }
vec3 kodla(vec3 c) { return max(1.055 * pow(max(c, vec3(0.0)), vec3(0.416666667)) - 0.055, vec3(0.0)); }
vec3 pano_al(vec3 d, float lod) {
	vec2 uv = vec2(atan(d.x, -d.z) * 0.15915494 + 0.5, acos(clamp(d.y, -1.0, 1.0)) * 0.31830989);
	vec3 c = textureLod(pano, uv, lod).rgb;
	return c * c * c * 6.0;
}
void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	pus = pus_kisa(CAMERA_POSITION_WORLD, wp);
}
void fragment() {
	vec2 uv = UV * olcek;
	vec4 a = texture(alb, uv) * renk;
#ifdef KISI_GOLGE
	// en kapalı köşe (0,16) ağzın içidir: siyah delik değil, koyu kırmızı dursun
	float ic = 1.0 - smoothstep(0.17, 0.27, COLOR.g);
	a.rgb *= mix(max(COLOR.rgb, vec3(0.50)), vec3(0.86, 0.66, 0.63), ic);
#else
#ifdef KOSE_RENGI
	a *= COLOR;
#endif
#endif
	vec3 m = texture(orm, uv).rgb;
#ifdef KISI_GOLGE
	m.r *= max(COLOR.g * COLOR.g, mix(0.05, 0.42, ic));   // yaka, koltuk altı parlamaz
#endif
	vec3 n = NORMAL;
#ifdef KABARTMA
	vec3 t = texture(nor, uv).xyz * 2.0 - 1.0;
	t.z = sqrt(max(0.0, 1.0 - dot(t.xy, t.xy)));
	n = normalize(TANGENT * t.x + BINORMAL * t.y + NORMAL * t.z);
#endif
	float kaba = clamp(m.g * kabalik, 0.05, 1.0);
	float mt = m.b * metal;
	vec3 c = dogrusal(a.rgb);
	vec3 nw = normalize((INV_VIEW_MATRIX * vec4(n, 0.0)).xyz);
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	vec3 uvw = hac_uv(wp + nw * 0.12);
	vec4 h0 = texture(hacim_0, uvw);
	vec4 h1 = texture(hacim_1, uvw);
	vec4 h2 = texture(hacim_2, uvw);
	vec3 bx = vec3(h0.a, h1.xy); vec3 by = vec3(h1.zw, h2.x); vec3 bz = h2.yzw;
	const vec3 L = vec3(0.3, 0.5, 0.2);
	vec3 yon = vec3(dot(bx, L), dot(by, L), dot(bz, L));
	float yl = length(yon);
	yon /= max(yl, 0.00001);
	// baskın yön + renkli doğrusal kalan: bir yanı sıcak, öbür yanı soğuk ışık alabilir
	vec3 I = max((bx * yon.x + by * yon.y + bz * yon.z) * 2.0, vec3(0.0));
	vec3 kal = (bx * nw.x + by * nw.y + bz * nw.z) - I * 0.5 * dot(nw, yon);
	vec3 gok = max(h0.rgb - I * 0.25 + kal, h0.rgb * 0.10);
	vec3 isik = (gok + I * max(dot(nw, yon), 0.0)) * mix(1.0, m.r, 0.85);
	isik += ek_isik * (0.35 + 0.65 * max(nw.y, 0.0));
	// yakın ateş ve lamba kişiyi düz altın rengine boyamasın
	isik = mix(vec3(dot(isik, vec3(0.30, 0.55, 0.15))), isik, 0.74);
	isik *= 0.90 / (1.0 + 0.42 * max(isik.r, max(isik.g, isik.b)));
	// projektörün dibinde kumaş beyaza patlamasın: 1,25'e yumuşak dayanır
	float ist = max(isik.r, max(isik.g, isik.b)) * 0.8; ist *= ist;
	isik /= sqrt(sqrt(1.0 + ist * ist));
	vec3 ng = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	float nv = max(dot(normalize(mix(nw, ng, 0.65)), v), 0.0);
	vec3 r = reflect(-v, nw);
	vec3 f0 = mix(vec3(0.04), c, mt);
	vec3 fr = f0 + (max(vec3(1.0 - kaba), f0) - f0) * pow(1.0 - nv, 5.0);
	float par = 1.0 - kaba;
#ifdef KISI_GOLGE
	float yansi = m.r * (1.0 - 0.75 * ic);
#else
	float yansi = mix(0.35, 1.0, m.r);
#endif
	vec3 cevre = max(h0.rgb + bx * r.x + by * r.y + bz * r.z, h0.rgb * 0.12);
	cevre /= 1.0 + 0.2 * max(cevre.r, max(cevre.g, cevre.b));
	cevre = mix(cevre, pano_al(r, 1.0 + kaba * 5.0), par * par);
	vec3 h = normalize(yon + v);
	float us = mix(8.0, 300.0, par * par);
	vec3 parla = min(I, vec3(2.0)) * pow(max(dot(nw, h), 0.0), us) * (us + 8.0) * 0.04 * (0.25 + 0.75 * mt) * max(dot(nw, yon), 0.0) * m.r;
	// kenar ışığı: arkadaki parlak hava ve lambalar silueti çizer
	float k = pow(1.0 - max(dot(ng, v), 0.0), 3.2);
	vec3 arka = max(h0.rgb - (bx * v.x + by * v.y + bz * v.z), vec3(0.0));
	arka /= 1.0 + 0.3 * max(arka.r, max(arka.g, arka.b));
	vec3 son = c * isik * (1.0 - mt) + (cevre * fr + parla * f0 * 14.0) * yansi + arka * k * 0.16 * kenar_guc * m.r;
#ifdef ISIMA
	son += dogrusal(texture(isl, uv).rgb * isima) * isima_guc;
#endif
	ALBEDO = kodla(c * (1.0 - mt));
	NORMAL = n;
	ROUGHNESS = kaba;
	SPECULAR = 0.4;
	EMISSION = kodla(son);
	FOG = pus;
#ifdef SAYDAM
	ALPHA = a.a;
#endif
#ifdef KESIK
	ALPHA = a.a;
	ALPHA_SCISSOR_THRESHOLD = kesim;
#endif
//TANI
}
void light() {
	if (!LIGHT_IS_DIRECTIONAL) {
		float nl = max(dot(NORMAL, LIGHT), 0.0);
		vec3 h = normalize(LIGHT + VIEW);
		float g = 1.0 - ROUGHNESS;
		float p = mix(6.0, 260.0, g * g);
		float s = pow(max(dot(NORMAL, h), 0.0), p) * (p + 8.0) * 0.04 * (0.05 + 0.3 * g);
		DIFFUSE_LIGHT += LIGHT_COLOR * nl * ATTENUATION * 0.31830989;
		SPECULAR_LIGHT += LIGHT_COLOR * nl * ATTENUATION * s * 0.31830989;
	}
}
"""

## Gök kubbesi: panorama ile haritanın pusu aynı çizimde (motorun kendi göğü pusu lambalardan alamaz).
const KUBBE := """
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, skip_vertex_transform;
uniform sampler2D gok : source_color, filter_linear, repeat_enable;
uniform sampler2D sunrise : source_color, filter_linear, repeat_enable;
uniform float dawn_phase = 0.0;
uniform float guc = 1.0;
varying vec3 yon;
varying vec4 pus;
%s
void vertex() {
	yon = VERTEX;
	// pus köşede hesaplanır: gök bütün ekranı kaplar, nokta başına hesap pahalıdır
	pus = pus_al(CAMERA_POSITION_WORLD, CAMERA_POSITION_WORLD + normalize(VERTEX) * 60.0);
	VERTEX = (VIEW_MATRIX * vec4(CAMERA_POSITION_WORLD + VERTEX * 190.0, 1.0)).xyz;
}
void fragment() {
	vec3 d = normalize(yon);
	vec2 uv = vec2(atan(d.x, -d.z) * 0.15915494 + 0.5, acos(clamp(d.y, -1.0, 1.0)) * 0.31830989);
	vec3 sky = textureLod(gok, uv, 0.0).rgb;
	if (dawn_phase > 0.0) {
		// Önce ufuk ısınır, ardından gökyüzünün üstü aydınlanır.
		float t = smoothstep(0.0, 1.0, dawn_phase + (0.5-d.y)*dawn_phase*(1.0-dawn_phase));
		sky = mix(sky, textureLod(sunrise, uv, 0.0).rgb, t);
	}
	ALBEDO = sky * guc;
	FOG = pus;
}
"""

static var aktif: Node
static var _golgelik := {}
static var _kubbe_golge: Shader

var _set := []            # [acik, kapali] -> dört ImageTexture3D
var _yer := Vector4.ZERO
var _kat := Vector4.ZERO
var _malzeme: Array[ShaderMaterial] = []
var _cevrilen := {}       # BaseMaterial3D -> ShaderMaterial
var _zemin: Array[ShaderMaterial] = []
var _pano: Texture2D
var _acik := true
var _kubbe: ShaderMaterial
var _taban := PUS_TABAN
var _yogun := PUS
var _govde := PackedVector4Array()

static func var_mi(ad: String) -> bool:
	return ResourceLoader.exists(DIR + ad + "_hacim.json") or FileAccess.file_exists(DIR + ad + "_hacim.json")

func yukle(ad: String) -> bool:
	name = "IsikHacmi"
	var bilgi: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + ad + "_hacim.json"))
	var ham := FileAccess.get_file_as_bytes(DIR + ad + "_hacim.bin")
	if not (bilgi is Dictionary) or ham.is_empty():
		return false
	var nx := int(bilgi.n[0])
	var ny := int(bilgi.n[1])
	var nz := int(bilgi.n[2])
	var dilim := nx * nz * 8
	if ham.size() != dilim * ny * 8:
		push_error("ışık hacmi boyu tutmuyor: %s" % ad)
		return false
	_yer = Vector4(bilgi.min[0], bilgi.min[1], 1.0 / (float(bilgi.max[0]) - float(bilgi.min[0])), 1.0 / (float(bilgi.max[1]) - float(bilgi.min[1])))
	_kat = Vector4(float(nx - 1) / nx, float(nz - 1) / nz, float(ny - 1) / ny, 1.0 / float(bilgi.tavan))
	var at := 0
	for durum in range(2):
		var dort := []
		for i in range(4):
			var resimler: Array[Image] = []
			for y in range(ny):
				var kat := Image.create_from_data(nx, nz, false, Image.FORMAT_RGBAH, ham.slice(at, at + dilim))
				if i == 3:
					kat.convert(Image.FORMAT_RGBE9995)   # pus hep artı: yarı boyda, okuması ucuz
				resimler.append(kat)
				at += dilim
			var doku := ImageTexture3D.new()
			doku.create(resimler[0].get_format(), nx, nz, ny, false, resimler)
			dort.append(doku)
		_set.append(dort)
	_pano = load(DIR + ad + "_pano_avlu.png") as Texture2D
	aktif = self
	_govde.resize(GOVDE)
	return true

func _enter_tree() -> void:
	if not _set.is_empty():
		aktif = self
	get_tree().node_added.connect(_yeni_dugum)

func _exit_tree() -> void:
	if aktif == self:
		aktif = null
	if get_tree().node_added.is_connected(_yeni_dugum):
		get_tree().node_added.disconnect(_yeni_dugum)

## Havaya göre pus: sisli gecede çok daha yoğun.
func hava(tur: String) -> void:
	_yogun = PUS * float({"fog": 3.4, "rain": 1.35, "storm": 1.6}.get(tur, 1.0))
	_param("pus_guc", _yogun)

func bagla(mat: ShaderMaterial, zemin := false) -> void:
	mat.set_shader_parameter("hac_yer", _yer)
	mat.set_shader_parameter("hac_kat", _kat)
	mat.set_shader_parameter("pus_guc", _yogun)
	mat.set_shader_parameter("pus_alb", PUS_ALB)
	mat.set_shader_parameter("pus_taban", _taban)
	_dokula(mat)
	_malzeme.append(mat)
	if zemin:
		_zemin.append(mat)

func _dokula(mat: ShaderMaterial) -> void:
	var dort: Array = _set[0 if _acik else 1]
	mat.set_shader_parameter("hacim_p", dort[3])
	if mat.has_meta("kisi"):
		for i in range(3):
			mat.set_shader_parameter("hacim_%d" % i, dort[i])

func elektrik(acik: bool) -> void:
	if acik == _acik:
		return
	_acik = acik
	for mat in _malzeme:
		_dokula(mat)

func _param(ad: String, deger: Variant) -> void:
	for mat in _malzeme:
		mat.set_shader_parameter(ad, deger)

## Şimşek ve şafak: her yere eklenen ışık.
func ek_isik(renk: Vector3) -> void:
	_param("ek_isik", renk)

func safak_orani(t: float) -> void:
	_taban = PUS_TABAN.lerp(Vector3(0.30, 0.215, 0.165), t * t)
	_param("pus_taban", _taban)
	if _kubbe != null:
		_kubbe.set_shader_parameter("dawn_phase", t)

func safak() -> void:
	safak_orani(1.0)
	ek_isik(Vector3(0.62, 0.50, 0.44))

func kubbe() -> void:
	if _kubbe_golge == null:
		_kubbe_golge = Shader.new()
		_kubbe_golge.code = KUBBE % GLSL
	_kubbe = ShaderMaterial.new()
	_kubbe.shader = _kubbe_golge
	_kubbe.set_shader_parameter("gok", load(DIR + "gok_gece.jpg"))
	_kubbe.set_shader_parameter("sunrise", load(DIR + "gok_safak.jpg"))
	# En son çizilir: binaların arkasında kalan gök hiç hesaplanmaz.
	_kubbe.render_priority = 100
	bagla(_kubbe)
	var top := SphereMesh.new()
	top.radius = 1.0
	top.height = 2.0
	top.radial_segments = 56
	top.rings = 28
	var mi := MeshInstance3D.new()
	mi.name = "GokKubbesi"
	mi.mesh = top
	mi.material_override = _kubbe
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = AABB(Vector3.ONE * -400.0, Vector3.ONE * 800.0)
	mi.layers = 1 << 1
	add_child(mi)

func kul(adet := 110) -> void:
	var golge := Shader.new()
	golge.code = KUL % GLSL
	var mat := ShaderMaterial.new()
	mat.shader = golge
	bagla(mat)
	var kare := QuadMesh.new()
	kare.size = Vector2(2, 2)
	var cok := MultiMesh.new()
	cok.transform_format = MultiMesh.TRANSFORM_3D
	cok.use_custom_data = true
	cok.mesh = kare
	cok.instance_count = adet
	var zar := RandomNumberGenerator.new()
	zar.seed = 2020
	for i in range(adet):
		cok.set_instance_transform(i, Transform3D.IDENTITY)
		cok.set_instance_custom_data(i, Color(zar.randf(), zar.randf(), zar.randf(), zar.randf()))
	cok.custom_aabb = AABB(Vector3(-400, -20, -400), Vector3(800, 120, 800))
	var dugum := MultiMeshInstance3D.new()
	dugum.name = "Kul"
	dugum.multimesh = cok
	dugum.material_override = mat
	dugum.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dugum)

# ------------------------------------------------------------------ kişi, araç ve eşyalar

func _yeni_dugum(node: Node) -> void:
	if node is MeshInstance3D:
		_giydir_sonra.call_deferred(node.get_instance_id())

func _giydir_sonra(kimlik: int) -> void:
	var node := instance_from_id(kimlik) as MeshInstance3D
	if node != null and node.is_inside_tree():
		giydir(node)

func giydir_hepsi(kok: Node) -> void:
	for node in kok.find_children("*", "MeshInstance3D", true, false):
		giydir(node as MeshInstance3D)

func giydir(mi: MeshInstance3D) -> void:
	if mi.material_override != null or mi.mesh == null or mi.has_meta("canli_isik"):
		return
	# Menüdeki vitrin kendi dünyasında, kendi lambalarıyla aydınlanır.
	if mi.get_viewport() != get_viewport():
		return
	for s in range(mi.mesh.get_surface_count()):
		var src := mi.get_active_material(s) as BaseMaterial3D
		if src == null or src.shading_mode == BaseMaterial3D.SHADING_MODE_UNSHADED or src.blend_mode != BaseMaterial3D.BLEND_MODE_MIX:
			continue
		mi.set_surface_override_material(s, cevir(src))

func cevir(src: BaseMaterial3D) -> ShaderMaterial:
	if _cevrilen.has(src):
		return _cevrilen[src]
	var bayrak := ""
	var kip := ["cull_back", "cull_front", "cull_disabled"][clampi(src.cull_mode, 0, 2)] as String
	match src.transparency:
		BaseMaterial3D.TRANSPARENCY_DISABLED: pass
		BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR, BaseMaterial3D.TRANSPARENCY_ALPHA_HASH: bayrak += "#define KESIK\n"
		_:
			bayrak += "#define SAYDAM\n"
			kip += ", blend_mix"
	if src.normal_enabled and src.normal_texture != null:
		bayrak += "#define KABARTMA\n"
	if src.emission_enabled:
		bayrak += "#define ISIMA\n"
	if src.vertex_color_use_as_albedo:
		bayrak += "#define KOSE_RENGI\n"
		if src.resource_name.begins_with("kisi") or src.resource_name.begins_with("sac"):
			bayrak += "#define KISI_GOLGE\n"
	var anahtar := kip + bayrak
	if not _golgelik.has(anahtar):
		var sh := Shader.new()
		sh.code = KISI % [kip, bayrak + GLSL]
		_golgelik[anahtar] = sh
	var mat := ShaderMaterial.new()
	mat.shader = _golgelik[anahtar]
	mat.set_meta("kisi", true)
	mat.set_shader_parameter("renk", src.albedo_color)
	mat.set_shader_parameter("alb", src.albedo_texture)
	if src.normal_enabled and src.normal_texture != null:
		mat.set_shader_parameter("nor", src.normal_texture)
	var orm: Texture2D = src.roughness_texture if src.roughness_texture != null else src.metallic_texture
	if src is ORMMaterial3D:
		orm = (src as ORMMaterial3D).orm_texture
	if orm != null:
		mat.set_shader_parameter("orm", orm)
	mat.set_shader_parameter("kabalik", src.roughness)
	mat.set_shader_parameter("metal", src.metallic)
	mat.set_shader_parameter("olcek", Vector2(src.uv1_scale.x, src.uv1_scale.y))
	mat.set_shader_parameter("kesim", src.alpha_scissor_threshold)
	if src.emission_enabled:
		mat.set_shader_parameter("isima", src.emission)
		mat.set_shader_parameter("isima_guc", src.emission_energy_multiplier)
		if src.emission_texture != null:
			mat.set_shader_parameter("isl", src.emission_texture)
	mat.set_shader_parameter("pano", _pano)
	bagla(mat)
	_cevrilen[src] = mat
	return mat

# ------------------------------------------------------------------ yerdeki gölgeler

func _process(_delta: float) -> void:
	if _zemin.is_empty():
		return
	var goz := get_viewport().get_camera_3d()
	if goz == null:
		return
	var yer := goz.global_position - goz.global_basis.z * 5.0
	var sira := []
	for node in get_tree().get_nodes_in_group("golge_govde"):
		var g := node as Node3D
		if g == null or not g.is_visible_in_tree():
			continue
		var p := g.global_position
		var uzak := p.distance_squared_to(yer)
		if uzak < 900.0:
			sira.append([uzak, p, float(g.call("golge_boyu")) if g.has_method("golge_boyu") else 1.65])
	sira.sort_custom(func(a, b): return a[0] < b[0])
	var n := mini(sira.size(), GOVDE)
	for i in range(GOVDE):
		_govde[i] = Vector4(sira[i][1].x, sira[i][1].y, sira[i][1].z, sira[i][2]) if i < n else Vector4(0, -100, 0, 1)
	for mat in _zemin:
		mat.set_shader_parameter("govde", _govde)
		mat.set_shader_parameter("govde_n", n)
