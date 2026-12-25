extends RefCounted
## İkinci yıl • Son Feribot. Aynı bilgiler harita, görev ve botlar için kullanılır.
const HACIM := preload("res://scripts/isik_hacmi.gd")
const BERTH := Vector3(0, 0, -22)
const RELAYS := [Vector3(-18, 0, -6), Vector3(18, 0, -6), Vector3(4, 0, 22)]
const RELAY_NAMES := ["BATI", "DOĞU", "GÜNEY"]
const RELAY_SECONDS := 6.0
const SIGNAL_RADIUS := 3.2
const SPAWNS := {
	"attack": [Vector3(-28,0,25),Vector3(28,0,25),Vector3(0,0,30),Vector3(30,0,2),Vector3(-30,0,2),Vector3(30,0,-21),Vector3(-30,0,-21)],
	"defense": [Vector3(-27,0,-22), Vector3(27,0,-22), Vector3(-27,0,4),Vector3(27,0,4),Vector3(0,0,-17),Vector3(17,0,17),Vector3(-17,0,17)]
}
const CONTAINERS := [
	[-1, 15, 0, 1, 2], [12, 12, 90, 2, 1], [-12, 9, 90, 0, 2],
	[22, 15, 0, 3, 2], [-21, 18, 0, 2, 1], [7, 3, 0, 1, 1],
	[-6, 0, 0, 2, 2], [23, 2, 90, 0, 2], [-23, 2, 90, 3, 1],
	[-10, -10, 90, 1, 2], [10, -10, 90, 3, 2], [23, -14, 0, 2, 1], [-23,-14,0,0,2]
]
const WATER := """
shader_type spatial;
render_mode ambient_light_disabled;
uniform sampler2D pano : filter_linear_mipmap, repeat_enable;
uniform sampler2D gurultu : filter_linear_mipmap, repeat_enable;
uniform float guc = 1.0;
uniform float kabar = 1.0;
varying vec3 dp;
vec3 kodla(vec3 c) { return max(1.055 * pow(max(c, vec3(0.0)), vec3(0.416666667)) - 0.055, vec3(0.0)); }
float dalga(vec2 q) {
	return texture(gurultu, q * 0.021 + vec2(TIME * 0.0060, TIME * 0.0035)).r * 0.62
		+ texture(gurultu, q.yx * 0.067 - vec2(TIME * 0.011, TIME * 0.008)).r * 0.27
		+ texture(gurultu, q * 0.23 + vec2(TIME * 0.022, -TIME * 0.017)).r * 0.11;
}
void vertex() {
	dp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	VERTEX.y += kabar * (0.10 * sin(dp.x * 0.31 + TIME * 0.9) + 0.07 * cos(dp.z * 0.47 + TIME * 0.7));
}
void fragment() {
	float e = 0.22;
	float h = dalga(dp.xz);
	vec3 n = normalize(vec3((h - dalga(dp.xz + vec2(e, 0.0))) * 3.4 * kabar, 1.0, (h - dalga(dp.xz + vec2(0.0, e))) * 3.4 * kabar));
	vec3 v = normalize((INV_VIEW_MATRIX * vec4(VIEW, 0.0)).xyz);
	float uzak = length(dp - CAMERA_POSITION_WORLD);
	n = normalize(mix(n, vec3(0.0, 1.0, 0.0), clamp(uzak / 220.0, 0.0, 0.7)));
	vec3 r = reflect(-v, n);
	r.y = abs(r.y) + 0.01;
	vec3 d = normalize(r + (dp - vec3(0.0, 1.8, 2.0)) * 0.016);
	vec2 uv = vec2(atan(d.x, -d.z) * 0.15915494 + 0.5, acos(clamp(d.y, -1.0, 1.0)) * 0.31830989);
	vec3 c = textureLod(pano, uv, 1.5 + uzak * 0.02).rgb;
	c = c * c * c * 6.0 * mix(0.3, 1.0, guc);
	float f = 0.03 + 0.97 * pow(1.0 - max(dot(n, v), 0.0), 5.0);
	ALBEDO = kodla(vec3(0.004, 0.012, 0.016));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	ROUGHNESS = 0.12;
	SPECULAR = 0.6;
	EMISSION = kodla(vec3(0.0016, 0.0045, 0.0062) * (0.6 + h) + c * f + vec3(0.02, 0.024, 0.028) * smoothstep(0.71, 0.80, h) * kabar);
	//PUS
}
"""

var m: Node3D
var deck: Node3D

## Görüntü gercek_harita.gd'den gelir (tools/harita/liman.py); burada yalnız çarpışma ve oynanış kurulur.
func build(map: Node3D) -> void:
	m = map
	deck = m._props()
	var steel: StandardMaterial3D = m.metal
	m.gercek = m.GERCEK.new()
	m.add_child(m.gercek)
	m.gercek.build("liman", m._wetness(), str(m.plan.weather) in ["rain", "storm"])
	m._power_lights.append_array(m.gercek.lamps(deck))
	m._gizli = true
	_box(Vector3(0,-.55,4), Vector3(70,1,62), steel).name = "Iskele"
	for sign_x in [-1,1]:
		_box(Vector3(34.5*sign_x,1,4),Vector3(1,2,62),steel)
	_box(Vector3(0,1,34.5), Vector3(70,2.1,1),steel)
	_box(Vector3(0,.43,-26.65),Vector3(69,.96,.42),steel)
	for x in [-25,-13,13,25]:
		m._cylinder(deck,Vector3(x,.28,-25.6),.32,.65,steel,true)
	for row in CONTAINERS:
		for level in range(row[4]):
			m._container(Vector3(row[0],level*2.61,row[1]),row[2],Color.WHITE)
	for x in [-18,18]:
		for side in [-1,1]:
			for z in [-23,-16]:
				_box(Vector3(x+side*3.8,.46,z),Vector3(1.4,1,1.9),steel)
				_box(Vector3(x+side*3.8,6,z),Vector3(.68,12,.68),steel)
		m._flood_pole(Vector3(x+signi(x)*8.0,0,7),Vector3(-58,180,0))
		m._flood_pole(Vector3(x,0,-24),Vector3(-50,0,0))
	for relay in RELAYS:
		_box(relay+Vector3(0,.92,-1.5), Vector3(1.5,1.93,.68),steel)
	for x in [-5.8,5.8]:
		m._jersey_barrier(deck, Vector3(x,0,-20),0)
		m._jersey_barrier(deck, Vector3(x,0,8),0)
	m._gizli = false
	for at in [Vector3(-13.5,0,19.5),Vector3(13.5,0,19.5),Vector3(-3.65,0,1.85),Vector3(8.4,0,-11.5)]:
		m._burning_barrel(at)
	m._vehicle(deck, "patrol", Vector3(-7,0,24),.38,false)
	m._car(Vector3(18,0,6),-.47,0,true)
	m._vehicle(deck, "police", Vector3(5.8,0,-15.5),.4,false)
	for row in [["polis_suv",Vector3(-9.6,0,-18.4),84.0],["sedan",Vector3(-20.5,0,30.4),4.0],["minivan",Vector3(21,0,30.8),177.0],["station",Vector3(-9,0,31),183.0],["sedan_bordo",Vector3(27.6,0,12.4),92.0],["yanik_minivan",Vector3(-27.4,0,-9.2),74.0]]:
		m._vehicle(deck,row[0],row[1],deg_to_rad(row[2]),false)
		m.cover_points.append(row[1])
	m._ek_engeller("liman")
	for p in [Vector3(-7,0,24),Vector3(18,0,6),Vector3(5.8,0,-15.5)]:
		m.cover_points.append(p)
	_sea()
	m._spawn_loot(Vector3(-15,0,13), "Gümrük deposu")
	m._spawn_loot(Vector3(8,0,10), "Tıbbi malzeme")
	m._spawn_loot(Vector3(-3,0,-8), "Yedek sigortalar")

func _box(pos: Vector3, size: Vector3, mat: Material) -> StaticBody3D:
	return m._box(deck,pos,size,mat,true)

func _sea() -> void:
	var sea := MeshInstance3D.new()
	sea.name = "Karadeniz"
	var plane := PlaneMesh.new()
	plane.size = Vector2(420,240)
	plane.subdivide_width = 60
	plane.subdivide_depth = 40
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	var pus: Node = m.gercek.hacim
	mat.shader.code = WATER
	if pus != null:
		mat.shader.code = WATER.replace("varying vec3 dp;", "varying vec3 dp;\n" + HACIM.GLSL).replace("//PUS", "FOG = pus_al(CAMERA_POSITION_WORLD, dp);")
		pus.bagla(mat)
	mat.set_shader_parameter("pano", load("res://assets/gercek/harita/liman_pano_avlu.png"))
	mat.set_shader_parameter("gurultu", load("res://assets/gercek/harita/dokular/gurultu.png"))
	mat.set_shader_parameter("kabar", 1.7 if str(m.plan.weather) == "storm" else 1.0)
	m.gercek.materials.append(mat)
	sea.position = Vector3(0,-1.35,-147)
	sea.visibility_range_end = 400.0
	sea.mesh = plane
	sea.material_override = mat
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	deck.add_child(sea)
