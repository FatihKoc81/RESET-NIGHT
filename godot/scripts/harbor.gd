extends RefCounted
## İkinci yıl • Son Feribot. Aynı bilgiler harita, görev ve botlar için kullanılır.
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
render_mode unshaded, cull_disabled;
varying vec3 p;
void vertex(){
	p = (MODEL_MATRIX * vec4(VERTEX,1.0)).xyz;
	VERTEX.y += 0.075*sin(p.x*.49+TIME*1.31)+0.044*cos(p.z*1.1+TIME);
}
void fragment(){
	float ripple = sin(p.x*3.3+sin(p.z*3.2-TIME*1.7))*0.22 + sin(p.z*12.3+TIME*2.1+cos(p.x*.9))*0.52;
	float d = abs(fract((p.x+2.2*ripple)/12.0)-0.5);
	float glint = pow(max(0.0,1.0-d*3.0),4.0)*smoothstep(-0.1,0.48,ripple);
	ALBEDO = vec3(.013,.069,.103)*(0.8+ripple*.45) + mix(vec3(.94,.34,.038),vec3(.12,.53,.8),step(0.,p.x))*glint;
}
"""

var m: Node3D
var steel: StandardMaterial3D
var rust: StandardMaterial3D
var amber: StandardMaterial3D
var cyan: StandardMaterial3D
var chalk: StandardMaterial3D
var glass: StandardMaterial3D
var red: StandardMaterial3D
var deck: Node3D

func build(map: Node3D) -> void:
	m = map
	deck = m._props()
	steel = m._mat(Color("#354552"), 0.36, 0.56)
	rust = m._mat(Color("#da6027"), 0.42, 0.45)
	amber = m._mat(Color("#ffac57"), 0.4)
	cyan = m._mat(Color("#58dffb"), 0.4)
	chalk = m._mat(Color("#b8b5a2"), 0.58)
	red = m._mat(Color("#ff432f"), 0.4)
	for lens in [amber,cyan,red]:
		lens.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glass = m._mat(Color("#162c3c"), 0.17, 0.4)
	m._merging = true
	var road: StandardMaterial3D = m._mat(Color("#434a51"), 0.52, 0.09)
	m._texture_material(road, .25, .04)
	road.normal_scale = .28
	_box(Vector3(0,-.55,4), Vector3(70,1,62), road, true).name = "Iskele"
	# Dış sınır kuzeyde alçak kalır, böylece su ve gemi görünür.
	for sign_x in [-1,1]:
		_box(Vector3(34.5*sign_x,1,4),Vector3(1,2,62),steel,true)
		_box(Vector3(34.5*sign_x,2.1,4),Vector3(1,.2,62),rust)
		for z in [-20,-5,10,25]:
			_box(Vector3(34*sign_x,2,z),Vector3(1,4,1),steel)
			_box(Vector3(34*sign_x,4.05,z),Vector3(.6,.16,.6),amber)
	_box(Vector3(0,1,34.5), Vector3(70,2.1,1),steel,true)
	_box(Vector3(0,.43,-26.65),Vector3(69,.96,.42),steel,true)
	_box(Vector3(0,.94,-26.65),Vector3(69,.09,.48),rust)
	for i in range(-15,16):
		_box(Vector3(i*2.15,.45,-26.42),Vector3(.64,.62,.045),chalk).rotation.z = -.35
	for x in [-25,-13,13,25]:
		m._cylinder(deck,Vector3(x,.28,-25.6),.32,.65,steel,true)
		m._cylinder(deck,Vector3(x,.63,-25.6),.43,.1,amber)
	for x in [-27,-15,-3,3,15,27]:
		for z in range(-23,31,4):
			_box(Vector3(x,-.035,z),Vector3(.105,.016,2.55),chalk)
	for z in [-18,21]:
		for x in [-18,0,18]:
			_box(Vector3(x,-.036,z),Vector3(9.2,.018,.18),rust)
	var colors := [Color("#975138"), Color("#285867"), Color("#a26f2b"), Color("#374977")]
	for row in CONTAINERS:
		for level in range(row[4]):
			m._container(Vector3(row[0],level*2.61,row[1]),row[2],colors[(row[3]+level)%4])
	for x in [-18,18]:
		_crane(x)
		_panel(0 if x < 0 else 1)
		m._flood_pole(Vector3(x+signi(x)*8.0,0,7),Vector3(-58,180,0))
		m._flood_pole(Vector3(x,0,-24),Vector3(-50,0,0))
		m._burning_barrel(Vector3(x*.75,0,19.5))
	if m.plan.waves.size() > 2:
		_panel(2)
	for i in range(7):
		CityKit.place(deck, "Building_Medium_2_001", Vector3(-45+i*15,0,45),180)
	m._vehicle(deck, "patrol", Vector3(-7,0,24),.38,false)
	m._car(Vector3(18,0,6),-.47,0,true)
	m._burning_barrel(Vector3(-3.65,0,1.85))
	m._burning_barrel(Vector3(8.4,0,-11.5))
	m._vehicle(deck, "police", Vector3(5.8,0,-15.5),.4,false)
	for p in [Vector3(-7,0,24),Vector3(18,0,6),Vector3(5.8,0,-15.5)]:
		m.cover_points.append(p)
	for x in [-5.8,5.8]:
		m._jersey_barrier(deck, Vector3(x,0,-20),0)
		m._jersey_barrier(deck, Vector3(x,0,8),0)
	_ship()
	_sea()
	m._spawn_loot(Vector3(-15,0,13), "Gümrük deposu")
	m._spawn_loot(Vector3(8,0,10), "Tıbbi malzeme")
	m._spawn_loot(Vector3(-3,0,-8), "Yedek sigortalar")
	m._finish_multimeshes()
	m._flush_merge()

func _box(pos: Vector3, size: Vector3, mat: Material, solid := false) -> StaticBody3D:
	return m._box(deck,pos,size,mat,solid)

func _strut(a: Vector3, b: Vector3, width: float, mat: Material) -> void:
	var v := b-a
	var up := Vector3.UP if absf(v.normalized().y) < .99 else Vector3.RIGHT
	_box((a+b)*.5,Vector3(width,width,v.length()),mat).basis = Basis.looking_at(v,up)

func _crane(x: int) -> void:
	# Palanga, gergi halatları, iki raylı vinç ve operatör kabini.
	for side in [-1,1]:
		var dx: float = x + side*3.8
		for z in [-23,-16]:
			_box(Vector3(dx,.46,z),Vector3(1.4,1,1.9),steel,true)
			_box(Vector3(dx,6,z),Vector3(.68,12,.68),rust,true)
			_box(Vector3(dx,1.32,z),Vector3(.72,.36,.72),chalk)
		_strut(Vector3(dx,1,-23),Vector3(dx,11,-16),.21,rust)
		_strut(Vector3(dx,1,-16),Vector3(dx,11,-23),.21,rust)
		_box(Vector3(dx,12,-24),Vector3(.85,.91,29),rust)
		_strut(Vector3(dx,12,-38),Vector3(dx,17,-21),.11,steel)
		_strut(Vector3(dx,12,-10),Vector3(dx,17,-21),.11,steel)
		_box(Vector3(dx,14.5,-21),Vector3(.43,5,.43),rust)
		_box(Vector3(dx,17.16,-21),Vector3(.33,.28,.33),red)
	for z in [-37,-28,-21,-16,-10]:
		_box(Vector3(x,12,z),Vector3(8,.67,.52),rust)
	_box(Vector3(x,10.8,-16),Vector3(2.6,1.8,2.4),steel)
	_box(Vector3(x,11,-14.76),Vector3(2.2,.68,.07),amber)
	_box(Vector3(x,8.9,-21),Vector3(5.8,.5,1.5),rust)
	for offset in [-2.3,2.3]:
		_strut(Vector3(x+offset,9,-21),Vector3(x+offset,12,-21),.07,steel)
	_box(Vector3(x,8.62,-21),Vector3(4.8,.07,.4),cyan)

func _panel(id: int) -> void:
	var pos: Vector3 = RELAYS[id] + Vector3(0,0,-1.5)
	_box(pos+Vector3.UP*.92, Vector3(1.5,1.93,.68),steel,true)
	_box(pos+Vector3(0,1.2,.36),Vector3(1.28,.98,.06),glass)
	_box(pos+Vector3(0,1.96,0), Vector3(1.47,.12,.66),cyan)
	for i in range(5):
		_box(pos+Vector3(-.43+.21*i,.97,.4),Vector3(.12,.2,.05),amber)
	_sign(pos+Vector3(0,1.47,.43), "PANO  0%d" % (id+1), .0042)

func _sign(pos: Vector3, title: String, size: float) -> void:
	var label := Label3D.new()
	label.font = preload("res://assets/fonts/BarlowCondensed-SemiBold.ttf")
	label.text = title
	label.position = pos
	label.pixel_size = size
	label.font_size = 56
	label.outline_size = 5
	deck.add_child(label)

func _ship() -> void:
	# Kademeli gövde, iki araç güvertesi, köprü, egzoz bacaları ve işaret fenerleri.
	_box(Vector3(0,.1,-34),Vector3(39,2.9,10.7),glass)
	_box(Vector3(0,-.55,-34),Vector3(38.8,.52,10.76),rust)
	_box(Vector3(-.7,1.95,-34),Vector3(36,1.1,10.5),chalk)
	_box(Vector3(1.2,3.65,-34),Vector3(30,2.7,9.2),chalk)
	_box(Vector3(-1.5,5.8,-34),Vector3(19,1.9,8.2),chalk)
	_box(Vector3(0,5.01,-34),Vector3(31.6,.23,10),steel)
	_box(Vector3(-1.5,6.88,-34),Vector3(20,.26,9.5),steel)
	_box(Vector3(-1.5,5.98,-29.85),Vector3(18.4,.99,.12),glass)
	for i in range(13):
		_box(Vector3(-9.95+i*1.4,5.99,-29.77),Vector3(1.14,.63,.06),amber if i%3 else cyan)
	for i in range(19):
		_box(Vector3(-12+i*1.48,3.95,-29.35),Vector3(.92,.64,.16),amber if i%4 else glass)
	# Feribotun üst güvertesindeki korkuluklar ve can simitleri.
	for y in [5.48,5.94]:
		_box(Vector3(0,y,-28.99),Vector3(31.5,.055,.065),steel)
	for i in range(-10,11):
		_box(Vector3(i*1.55,5.54,-28.99),Vector3(.055,.9,.06),steel)
	for x in [-13,-6,4,12]:
		for k in range(12):
			var theta := TAU*k/12.0
			var pos := Vector3(x+.37*cos(theta),5.53+.37*sin(theta),-28.86)
			_box(pos,Vector3(.16,.20,.10),chalk if k%3==0 else red).rotation.z = theta
	for x in [-7,6]:
		_box(Vector3(x,8.3,-34),Vector3(2.25,3.1,2.3),rust)
		_box(Vector3(x,9.9,-34),Vector3(2.35,.52,2.42),steel)
		_box(Vector3(x,10.31,-34),Vector3(.25,.28,.25),red)
	_strut(Vector3(0,6.7,-32),Vector3(0,12.7,-32),.18,chalk)
	_box(Vector3(0,11,-32),Vector3(4,.12,.16),chalk)
	_box(Vector3(0,12.8,-32),Vector3(.31,.31,.31),cyan)
	_sign(Vector3(0,1.91,-28.69), "K A R A D E N İ Z    •    0 7", .018)
	for x in [-3.6,3.6]:
		_box(Vector3(x,1.5,-26.3),Vector3(.14,3,.14),steel)
		_box(Vector3(x,3,-26.3),Vector3(.43,.33,.4),cyan)
	_box(Vector3(0,3.1,-26.25), Vector3(7,.22,.3),steel)

func _sea() -> void:
	var sea := MeshInstance3D.new()
	sea.name = "Karadeniz"
	var plane := PlaneMesh.new()
	plane.size = Vector2(210,140)
	plane.subdivide_width = 48
	plane.subdivide_depth = 46
	var mat := ShaderMaterial.new()
	mat.shader = Shader.new()
	mat.shader.code = WATER
	sea.position = Vector3(0,-1.02,-96)
	sea.visibility_range_end = 180.0
	sea.mesh = plane
	sea.material_override = mat
	sea.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	deck.add_child(sea)
