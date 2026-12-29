extends Node3D
## Original, deterministic real-time opening. This is a fictional street,
## not a tactical gameplay scene; no enemies, weapons or combat nodes.
const HUMAN := preload("res://scripts/human_model.gd")
const TEX := "res://assets/gercek/harita/dokular/"
const SHOP_NAMES := ["MAHALLE FIRINI", "KAHVE & ÇAY", "KİTAP EVİ", "MAHALLE MARKETİ", "ÇİÇEKÇİ", "TERZİ"]
const SHOP_COLORS := [Color("#c9a17a"), Color("#7e9382"), Color("#a7a58a"), Color("#b59b78"), Color("#728c89"), Color("#987c71")]
const OPEN_END := 3.1
const CLOSE_END := 8.7
const NIGHT_END := 16.5
const DAWN_END := 19.1
const END := 22.0
var shops: Array[Dictionary] = []
var people: Array[Dictionary] = []
var vehicles: Array[Node3D] = []
var street_lamps: Array[Dictionary] = []
var apartment_windows: Array[StandardMaterial3D] = []
var materials := {}
var camera: Camera3D
var environment: Environment
var sky_material: ProceduralSkyMaterial
var light: DirectionalLight3D
var accent: DirectionalLight3D
var time := 0.0
var phase := "LIFE"
var shutter_count := 0
var street_people := 0
var shops_lit := 0
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 72023
	_make_atmosphere()
	_make_street()
	camera = Camera3D.new()
	camera.name = "OpeningStreetCamera"
	camera.near = 0.06
	camera.far = 130.0
	camera.fov = 50.0
	add_child(camera)
	camera.make_current()
	seek(0.0)

func _material(color: Color, tex := "", metal := 0.0, rough := .88, glow := 0.0, uv := Vector3(1,1,1)) -> StandardMaterial3D:
	var key := "%s|%s|%s|%s|%s|%s" % [str(color),tex,metal,rough,glow,str(uv)]
	if materials.has(key):
		return materials[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.roughness = rough
	m.metallic = metal
	m.uv1_scale = uv
	if not tex.is_empty():
		var path := TEX + tex + ".jpg"
		if ResourceLoader.exists(path):
			m.albedo_texture = load(path) as Texture2D
			if tex.ends_with("_alb"):
				var normal_path:=TEX+tex.trim_suffix("_alb")+"_nor.jpg"
				if ResourceLoader.exists(normal_path):
					m.normal_enabled=true
					m.normal_texture=load(normal_path) as Texture2D
					m.normal_scale=.70
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = color
		m.emission_energy_multiplier = glow
	materials[key] = m
	return m

func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, mat: StandardMaterial3D) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	instance.mesh = mesh
	instance.material_override = mat
	parent.add_child(instance)
	instance.position = pos
	return instance

func _box(parent: Node3D, pos: Vector3, size: Vector3, mat: StandardMaterial3D) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _mesh(parent,mesh,pos,mat)

func _pole(parent: Node3D, pos: Vector3, radius: float, height: float, mat: StandardMaterial3D, top_radius := -1.0) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius if top_radius < 0.0 else top_radius
	mesh.height = height
	mesh.radial_segments = 9
	return _mesh(parent,mesh,pos,mat)

func _sign(parent: Node3D, pos: Vector3, title: String, color: Color, size := 39) -> Label3D:
	var l := Label3D.new()
	l.text = title
	l.font = load("res://assets/fonts/BarlowCondensed-SemiBold.ttf") as Font
	l.font_size = size
	l.outline_size = 2
	l.modulate = color
	l.pixel_size = .009
	l.position = pos
	parent.add_child(l)
	return l

func _make_atmosphere() -> void:
	var w := WorldEnvironment.new()
	environment = Environment.new()
	environment.background_mode = Environment.BG_SKY
	var sky := Sky.new()
	sky_material = ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#536d87")
	sky_material.sky_horizon_color = Color("#d3a67e")
	sky_material.ground_horizon_color = Color("#a69d8b")
	sky_material.ground_bottom_color = Color("#303740")
	sky_material.sun_angle_max = 15.0
	sky.sky_material = sky_material
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#c6c9cf")
	environment.ambient_light_energy = .74
	environment.fog_enabled = true
	environment.fog_light_color = Color("#a4aab2")
	environment.fog_density = .012
	environment.fog_sky_affect = .4
	environment.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	w.environment = environment
	add_child(w)
	light = DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-20,-42,0)
	light.light_color = Color("#f3c893")
	light.light_energy = 1.18
	light.shadow_enabled = true
	light.directional_shadow_max_distance = 65.0
	add_child(light)
	accent = DirectionalLight3D.new()
	accent.rotation_degrees = Vector3(-11,128,0)
	accent.light_color = Color("#98b5e3")
	accent.light_energy = .24
	add_child(accent)

func _make_street() -> void:
	var asphalt := _material(Color("#82827f"), "asfalt_alb",0,.93,0,Vector3(16,1,5))
	var pavement := _material(Color("#a49e93"), "beton_zemin_alb",0,.9,0,Vector3(10,1,2))
	var dark := _material(Color("#323b43"),"siyah_boya_alb",.12,.75)
	var trim := _material(Color("#9b9990"),"beton_acik_alb")
	var curb := _material(Color("#b8b1a2"),"beton_alb")
	_box(self,Vector3(0,-.18,6.8),Vector3(132,.30,10.0),asphalt)
	_box(self,Vector3(0,.0,.9),Vector3(132,.16,3.8),pavement)
	_box(self,Vector3(0,.045,2.78),Vector3(132,.15,.16),curb)
	_box(self,Vector3(0,-.005,12.05),Vector3(132,.22,2.4),pavement)
	# Painted road and zebra crossing. Repetition establishes normal commuter life.
	for i in range(44):
		_box(self,Vector3(-61+i*2.8,.001,7.0),Vector3(1.4,.022,.11),_material(Color("#b8b6aa")))
	for j in range(8):
		_box(self,Vector3(-1.7+j*.48,.006,6.8),Vector3(.30,.018,7.9),_material(Color("#c1bab0")))
	for i in range(SHOP_NAMES.size()):
		var x := -15.25 + float(i)*6.1
		_make_shop(x,i)
	# Residential skyline, rooftops and distant apartment facades.
	for i in range(12):
		var x := -38.0 + i*6.8
		var h := 8.0 + float(i%4)*2.2
		var type: String = ["beton_alb","c_Brownstone_Facade_Flr_2_alb","c_E_Facade_Flr_1_alb"][i%3]
		_box(self,Vector3(x,h*.5,-10.6),Vector3(6.0,h,5.0),_material(Color("#696e75"),type,0,.89,0,Vector3(1,2,1)))
		_box(self,Vector3(x,h+.12,-10.6),Vector3(6.3,.25,5.3),dark)
		for floor in range(2):
			for j in range(2):
				var window_mat:=_material(Color("#bba88e"),"",.1,.64,.42).duplicate() as StandardMaterial3D
				_box(self,Vector3(x-1.3+j*2.6,3.2+floor*2.4,-8.02),Vector3(.92,1.35,.035),window_mat)
				apartment_windows.append(window_mat)
	# Streetlights, benches, potted trees, small normal-life details.
	for i in range(6):
		var x:float=-17.0+i*6.6
		_pole(self,Vector3(x,2.65,2.66),.10,5.3,dark,.075)
		_box(self,Vector3(x,5.08,3.25),Vector3(.13,.16,1.22),dark)
		var lampmat := _material(Color("#dcbb88"),"",.15,.35,.46).duplicate() as StandardMaterial3D
		var lamp := _box(self,Vector3(x,4.99,3.82),Vector3(.58,.11,.43),lampmat)
		var lamp_light := OmniLight3D.new()
		lamp_light.position=Vector3(x,4.65,3.76)
		lamp_light.light_color=Color("#ffc887")
		lamp_light.omni_range=7.8
		lamp_light.light_energy=0.0
		lamp_light.shadow_enabled=false
		add_child(lamp_light)
		street_lamps.append({"mesh":lamp,"light":lamp_light,"mat":lampmat})
	for x in [-13.4,-1.7,10.3]:
		_box(self,Vector3(x,.42,2.02),Vector3(1.36,.17,.46),_material(Color("#936b4a"),"ahsap_alb"))
		for s in [-1,1]:
			_box(self,Vector3(x+s*.51,.22,2.02),Vector3(.10,.43,.39),dark)
		_box(self,Vector3(x,.67,1.85),Vector3(1.36,.29,.10),_material(Color("#936b4a"),"ahsap_alb"))
	for x in [-17.45,-5.3,6.9,18.9]:
		_box(self,Vector3(x,.35,1.90),Vector3(.75,.70,.75),trim)
		_pole(self,Vector3(x,1.4,1.9),.10,1.8,_material(Color("#5e4934"),"kabuk_alb"))
		for j in range(11):
			var foliage := SphereMesh.new()
			foliage.radial_segments=7; foliage.rings=4
			foliage.radius=.32+_rng.randf_range(.03,.17)
			foliage.height=.64+_rng.randf_range(.08,.4)
			var leaf:=_mesh(self,foliage,Vector3(x+sin(float(j)*2.1)*.52,2.30+float(j%4)*.22,1.9+cos(float(j)*2.1)*.46),_material(Color("#485b40").lerp(Color("#78845a"),_rng.randf_range(0,.6))))
			leaf.scale=Vector3(.88,1.18,.82)
			leaf.rotation_degrees=Vector3(_rng.randf_range(-20,20),_rng.randf_range(0,360),_rng.randf_range(-20,20))
	# The block continues beyond the animated storefronts, so the road never
	# ends in a featureless void when the camera looks along it at night.
	for index in range(8):
		var side:float=-1.0 if index<4 else 1.0
		var xx:float=side*(21.9+float(index%4)*6.2)
		var bh:float=6.4+float(index%3)*1.8
		var facade:=_material(Color("#827f77").lerp(Color("#4d565d"),float(index%3)*.28),"c_Brownstone_Facade_Flr_2_alb",0,.9,0,Vector3(1,2,1))
		_box(self,Vector3(xx,bh*.5,-2.5),Vector3(5.9,bh,5.0),facade)
		_box(self,Vector3(xx,bh+.10,-2.5),Vector3(6.2,.23,5.24),dark)
		for floor in range(2):
			for k in [-1,0,1]:
				var wx:float=xx+float(k)*1.62
				var wy:float=3.1+float(floor)*2.0
				var glass:=_material(Color("#826f59"),"",.10,.55,.30).duplicate() as StandardMaterial3D
				_box(self,Vector3(wx,wy,.055),Vector3(.90,1.17,.11),dark)
				_box(self,Vector3(wx,wy,.12),Vector3(.72,.98,.04),glass)
				apartment_windows.append(glass)
	_make_civilians()
	_make_vehicles()

func _make_shop(x: float, index: int) -> void:
	var root := Node3D.new()
	root.position = Vector3(x,.08,0.0)
	add_child(root)
	var facade := _material(SHOP_COLORS[index],"siva_alb",0,.86,0,Vector3(1,2,1))
	var concrete := _material(Color("#a9a398"),"beton_acik_alb")
	var metal := _material(Color("#4c5559"),"celik_alb",.43,.47)
	var inset := _material(Color("#403632"),"ahsap_alb")
	var top := _material(Color("#514b45"),"c_Brownstone_Facade_Flr_2_alb")
	_box(root,Vector3(0,3.8,-2.3),Vector3(5.75,7.6,4.45),facade)
	# Shopfront is at positive Z, replacing visual facade at ground level.
	_box(root,Vector3(0,1.8,.045),Vector3(4.80,3.42,.10),inset)
	_box(root,Vector3(0,3.65,.18),Vector3(5.63,.31,.36),concrete)
	_box(root,Vector3(0,4.15,.19),Vector3(5.30,.57,.22),top)
	for side in [-1,1]:
		_box(root,Vector3(side*2.53,1.80,.24),Vector3(.30,3.62,.36),concrete)
		_box(root,Vector3(side*2.82,4.0,.20),Vector3(.15,7.7,.20),concrete)
	var sign_back := _material(Color("#283533"),"",.20,.7)
	_box(root,Vector3(0,3.97,.38),Vector3(4.65,.47,.10),sign_back)
	var label := _sign(root,Vector3(0,3.97,.45),SHOP_NAMES[index],Color("#ffdfaf"),35)
	# Glazed doors and shop interior. Warm display window has distinct dynamic material.
	var glowmat := _material(Color("#ad8557"),"",.08,.60,.45).duplicate() as StandardMaterial3D
	_box(root,Vector3(-1.17,1.75,.205),Vector3(2.14,2.82,.055),glowmat)
	_box(root,Vector3(1.18,1.75,.205),Vector3(2.14,2.82,.055),glowmat)
	for xx in [-2.28,-1.15,0.0,1.16,2.28]:
		_box(root,Vector3(xx,1.73,.28),Vector3(.065,2.95,.12),metal)
	for y in [.30,1.24,2.45,3.20]:
		_box(root,Vector3(0,y,.29),Vector3(4.64,.065,.12),metal)
	# Goods/shelves appear as warm-lit silhouettes behind the glass.
	for row in range(3):
		_box(root,Vector3(-1.22,.56+row*.72,.34),Vector3(1.82,.055,.09),inset)
		for item in range(4):
			var itemmat := _material([Color("#735e47"),Color("#a97755"),Color("#8f9c6f"),Color("#cfb2a0")][(index+item+row)%4])
			_box(root,Vector3(-1.91+item*.44,.43+row*.72,.345),Vector3(.18,.24+float((row+item)%2)*.08,.09),itemmat)
	_box(root,Vector3(1.28,.45,.35),Vector3(1.72,.68,.13),inset)
	for item in range(3):
		_box(root,Vector3(.73+item*.50,.92,.36),Vector3(.26,.29,.09),_material(SHOP_COLORS[(index+item+1)%6]))
	# Physical corrugated rolling shutter: each slat reveals downward.
	_box(root,Vector3(0,3.58,.49),Vector3(4.72,.27,.35),metal)
	_box(root,Vector3(-2.30,1.77,.47),Vector3(.09,3.35,.12),metal)
	_box(root,Vector3(2.30,1.77,.47),Vector3(.09,3.35,.12),metal)
	var slats: Array[MeshInstance3D] = []
	var shutter_mat := _material(Color("#87908b"),"kepenk_alb",.38,.46)
	var rib_mat := _material(Color("#596360"),"kepenk_alb",.45,.43)
	for k in range(18):
		var y:float=3.38-float(k)*.173
		var slat := _box(root,Vector3(0,y,.49),Vector3(4.52,.171,.085),shutter_mat)
		_box(slat,Vector3(0,-.06,.058),Vector3(4.52,.026,.045),rib_mat)
		slat.hide()
		slats.append(slat)
	# Top apartments, fascia and window trim.
	for floor in [0,1]:
		var y:float=4.90+float(floor)*1.59
		for j in [-1,0,1]:
			var xx:float=float(j)*1.62
			var wmat := _material(Color("#9f9b87"),"",.15,.55,.40).duplicate() as StandardMaterial3D
			_box(root,Vector3(xx,y,.04),Vector3(.98,1.14,.10),metal)
			_box(root,Vector3(xx,y,.11),Vector3(.83,.99,.06),wmat)
			_box(root,Vector3(xx,y-.59,.17),Vector3(1.13,.12,.31),concrete)
			_box(root,Vector3(xx,y,.17),Vector3(.04,.98,.06),metal)
			apartment_windows.append(wmat)
	_box(root,Vector3(0,7.74,-2.2),Vector3(6.02,.25,4.74),concrete)
	var lamp:=OmniLight3D.new()
	lamp.position=Vector3(0,2.75,.80)
	lamp.light_color=Color("#f1b36c")
	lamp.omni_range=4.1
	lamp.light_energy=1.0
	lamp.shadow_enabled=false
	root.add_child(lamp)
	shops.append({"slats":slats,"warm":glowmat,"sign":label,"lamp":lamp,"index":index})

func _make_civilians() -> void:
	var models := ["raider_casual","raider_denim","defender_f","raider_worker","raider_punk_f","survivor"]
	# Existing licensed project humans, explicitly unarmed and unmasked.
	for i in range(models.size()):
		var person := Node3D.new()
		person.set_script(HUMAN)
		person.set("model",models[i])
		person.set("weapon","none")
		person.set("mask_style",-2)
		add_child(person)
		people.append({"node":person,"start":Vector3(-17.0+i*5.2,.16,1.15+float(i%2)*.65),"dir":1.0 if i%2==0 else -1.0,"end":5.7+float(i%3)*.60})

func _make_vehicles() -> void:
	for model in ["hatchback","sedan_bordo"]:
		var path := "res://assets/gercek/araclar/%s.glb" % model
		var packed := load(path) as PackedScene
		if packed != null:
			var car := packed.instantiate() as Node3D
			if car != null:
				add_child(car)
				car.rotation.y = PI*.5 if vehicles.is_empty() else -PI*.5
				vehicles.append(car)

static func _smooth(v: float) -> float:
	var u := clampf(v,0.0,1.0)
	return u*u*(3.0-2.0*u)

func seek(seconds: float) -> void:
	if camera == null: return
	time = clampf(seconds,0.0,END)
	var dawn := time >= NIGHT_END and time < DAWN_END
	var outro := time >= DAWN_END
	phase = "LIFE" if time < OPEN_END else ("CLOSING" if time < CLOSE_END else ("DAWN" if dawn else ("TITLE" if outro else "NIGHT")))
	var night := _smooth((time-2.1)/6.7)
	if dawn:
		night = lerpf(1.0,.10,_smooth((time-NIGHT_END)/.85))
	if outro:
		night = 1.0
	sky_material.sky_top_color = Color("#597d9c").lerp(Color("#101827"),night)
	sky_material.sky_horizon_color = Color("#e0ab78").lerp(Color("#4c5569"),night)
	sky_material.ground_horizon_color = Color("#a29e8b").lerp(Color("#34404a"),night)
	light.light_color = Color("#f4c38d").lerp(Color("#7d96c1"),night)
	light.light_energy = lerpf(1.15,.13,night)
	accent.light_energy = lerpf(.25,.33,night)
	environment.ambient_light_color = Color("#d5d7d5").lerp(Color("#7488ad"),night)
	environment.ambient_light_energy = lerpf(.63,.34,night)
	environment.fog_light_color = Color("#aeb0ae").lerp(Color("#394c63"),night)
	environment.fog_density = lerpf(.010,.020,night)
	shutter_count=0
	shops_lit=0
	for shop: Dictionary in shops:
		var i:int=shop.index
		var p := _smooth((time-(3.0+float(i)*.30))/2.25)
		if dawn: p=1.0-_smooth((time-NIGHT_END-.35-float(i)*.05)/1.20)
		if outro: p=1.0
		var slats: Array = shop.slats
		for k in range(slats.size()):
			var visible_fraction := clampf(p*float(slats.size())-float(k),0.0,1.0)
			_set_slat(slats[k],visible_fraction)
			if visible_fraction>.99: shutter_count+=1
		var lit := 1.0-_smooth((p-.44)/.52)
		shop.warm.emission_energy_multiplier=lerpf(.0,.48,lit)
		shop.warm.albedo_color=Color("#332d30").lerp(Color("#ad8557"),lit)
		shop.sign.modulate=Color("#4f535b").lerp(Color("#ffdfaf"),lit)
		shop.lamp.light_energy=lit*.84
		if lit>.5: shops_lit+=1
	for i in range(apartment_windows.size()):
		var mat:=apartment_windows[i]
		var lit := lerpf(.45,.12,night)
		if i%5==0: lit+=night*.18
		mat.emission_energy_multiplier=lit
	for i in range(street_lamps.size()):
		var lamp:=street_lamps[i]
		var strength:=night*lerpf(.95,1.45,float(i%3)/2.0)
		lamp.light.light_energy=strength
		lamp.mat.emission_energy_multiplier=.15+strength
	street_people=0
	for i in range(people.size()):
		var p:=people[i]
		var person:Node3D=p.node
		var walk_t:=time
		var keep:=time<float(p.end)
		if dawn:
			walk_t=time-NIGHT_END+float(i%2)*.5
			keep=i<4 and night<.6
		if outro: keep=false
		person.visible=keep
		if keep:
			street_people+=1
			var start:Vector3=p.start
			var dir:float=p.dir
			person.position=start+Vector3(dir*walk_t*1.15,0,.0)
			person.rotation.y=-dir*PI*.5
			person.locomotion(1.15)
			var anim:AnimationPlayer=person.get("anim")
			if anim!=null and anim.current_animation_length>.01:
				anim.seek(fposmod(walk_t+float(i)*.17,anim.current_animation_length),true)
	for i in range(vehicles.size()):
		var car:=vehicles[i]
		var keep:=time<6.8
		var travel:=time
		if dawn: keep=night<.55; travel=time-NIGHT_END+2.0
		if outro: keep=false
		car.visible=keep
		car.position=Vector3(-23.0+travel*5.2,.02,9.10) if i==0 else Vector3(24.0-travel*4.8,.02,5.12)
	_camera_shot(time)

func _set_slat(slat: MeshInstance3D, fraction: float) -> void:
	slat.visible=fraction>.001
	slat.scale.y=maxf(.001,fraction)

func _camera_shot(t: float) -> void:
	var p:Vector3
	var target:Vector3
	var fov:=50.0
	if t<OPEN_END:
		var u:=_smooth(t/OPEN_END)
		p=Vector3(-19.0,3.5,10.8).lerp(Vector3(-9.0,2.65,8.7),u)
		target=Vector3(-8.0,2.7,.1).lerp(Vector3(-4.0,2.3,.25),u)
	elif t<6.0:
		var u:=_smooth((t-OPEN_END)/(6.0-OPEN_END))
		p=Vector3(-5.7,1.85,5.4).lerp(Vector3(4.3,1.65,5.5),u)
		target=Vector3(-3.0,1.75,.25).lerp(Vector3(4.3,1.7,.42),u)
		fov=39
	elif t<CLOSE_END:
		var u:=_smooth((t-6.0)/(CLOSE_END-6.0))
		p=Vector3(15.2,2.25,5.8).lerp(Vector3(10.75,2.07,6.5),u)
		target=Vector3(12.15,1.83,.3).lerp(Vector3(9.15,1.85,.35),u)
		fov=40
	elif t<NIGHT_END:
		var u:=_smooth((t-CLOSE_END)/(NIGHT_END-CLOSE_END))
		p=Vector3(20.0,4.2,11.8).lerp(Vector3(10.0,7.25,13.6),u)
		target=Vector3(2.0,2.1,0.2).lerp(Vector3(-2.0,2.75,.2),u)
		fov=53
	elif t<DAWN_END:
		var u:=_smooth((t-NIGHT_END)/(DAWN_END-NIGHT_END))
		p=Vector3(-15.5,3.35,10.5).lerp(Vector3(-10.0,2.7,9.0),u)
		target=Vector3(-6.5,2.8,.2)
		fov=49
	else:
		var u:=_smooth((t-DAWN_END)/(END-DAWN_END))
		p=Vector3(15.2,6.5,12.5).lerp(Vector3(7.5,7.9,13.7),u)
		target=Vector3(-1.5,2.8,.2)
		fov=55
	camera.position=p
	camera.fov=fov
	camera.look_at(target,Vector3.UP)
