extends RefCounted
## Original fictional passenger liner. Geometry grouped into per-room/material MultiMeshes.
## Main mission is all on deck 6; the atrium balcony is an explorable second storey.
const HOLD := Vector3(0,0,-3)
const ENTRIES := [Vector3(0,.06,30), Vector3(0,.06,-31), Vector3(-11,.06,0), Vector3(11,.06,0), Vector3(-8,.06,-32), Vector3(11,.06,26), Vector3(8,.06,-32), Vector3(-11,.06,26)]
const Q := preload("res://scripts/graphics_quality.gd")
var m: Node3D
var root: Node3D
var geometry: Dictionary = {}
var solid: StaticBody3D
var blocked: Array[Rect2] = []
var paths := AStarGrid2D.new()
var route_cache: Dictionary = {}
var cache_epoch := -1
var mats: Dictionary = {}
var quality := 0
var zone := "atrium"
var structure := BoxMesh.new()
var column := CylinderMesh.new()
var ring := TorusMesh.new()

func build(map: Node3D) -> void:
	m = map
	quality = Q.quality()
	root = Node3D.new()
	root.name = "MaviUfuk"
	m._props().add_child(root)
	solid = StaticBody3D.new()
	solid.name = "GemiCatisma"
	root.add_child(solid)
	structure.size = Vector3.ONE
	column.radial_segments = 16 if quality == Q.LOW else 24
	column.rings = 0
	column.top_radius = .5
	column.bottom_radius = .5
	column.height = 1.0
	ring.inner_radius = .34
	ring.outer_radius = .5
	ring.rings = 20
	ring.ring_segments = 8
	_materials()
	zone = "shell"
	_box(Vector3(0,-.45,0),Vector3(31,.9,72),"hull",true,false)
	_box(Vector3(0,.001,0),Vector3(30.5,.021,71.5),"teak")
	_box(Vector3(0,-1.9,0),Vector3(30,3,69),"hull")
	_box(Vector3(0,-3.6,0),Vector3(23,1.2,59),"navy")
	# deck perimeter rail: shallow visible rail and continuous collision, no off-deck fall.
	for s in [-1,1]:
		var x: float = s*15.1
		_box(Vector3(x,.10,0),Vector3(.35,.2,71),"white",true)
		_box(Vector3(x,.63,0),Vector3(.14,1.15,71),"glass",true)
		_box(Vector3(x,1.2,0),Vector3(.18,.15,71),"brass")
		for z in range(-34,35,3):
			_box(Vector3(x,.63,z),Vector3(.13,1.15,.13),"brass")
		_box(Vector3(0,.62,s*35.6),Vector3(30,1.24,.2),"white",true)
		_box(Vector3(0,1.30,s*35.6),Vector3(30,.11,.24),"brass")
	_atrium()
	_cabins()
	_restaurant()
	_deck()
	_ocean()
	_flush()
	_navigation()
	for row in [[Vector3(0,0,13.2),"Kabin servisi"],[Vector3(0,0,-18),"Restoran servisi"],[Vector3(11,0,29),"Güverte ikmali"]]:
		m._spawn_loot(row[0],row[1])

func _materials() -> void:
	_make("white", Color("#d4d3c7"), .42, .08,"wall")
	_make("wall", Color("#b7aa8f"), .65,0.0,"wall")
	_make("brass", Color("#bb9963"), .27, .72)
	_make("navy", Color("#253f59"), .45, .3)
	_make("hull", Color("#d0d5d6"), .5, .25)
	_make("marble", Color("#e7d7bb"), .19, .16, "marble")
	_make("marble_dark", Color("#45444f"), .22, .25, "marble")
	_make("wood", Color("#705039"), .40, .08, "wood")
	_make("teak", Color("#a98a62"), .52, .03, "teak")
	_make("carpet", Color("#315464"), .92, 0.0, "carpet")
	_make("steel", Color("#8c9ca6"), .26, .72)
	_make("glass", Color(.30,.58,.74,.34), .07, .15)
	mats.glass.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mats.glass.cull_mode = BaseMaterial3D.CULL_DISABLED
	_make("window", Color("#284f68"), .18, .43)
	_make("cream", Color("#f0e7d3"), .85)
	_make("linen", Color("#d9e0da"), .96, 0, "carpet")
	_make("orange", Color("#e57e33"), .65)
	_make("black", Color("#151e2a"), .55, .18)
	_make("velvet", Color("#645650"), .85, 0, "carpet")
	_make("green", Color("#4a6956"), .72)
	_make("light",Color("#fff0c8"), .33)
	mats.light.emission_enabled=true
	mats.light.emission=Color("#ffd68a")
	mats.light.emission_energy_multiplier=1.1
	_make("blue_light",Color("#a8dfea"), .32)
	mats.blue_light.emission_enabled=true
	mats.blue_light.emission=Color("#74e2fa")
	mats.blue_light.emission_energy_multiplier=.9
	_make("red_light",Color("#e34a40"), .4)
	mats.red_light.emission_enabled=true
	mats.red_light.emission=Color("#e33c32")
	mats.red_light.emission_energy_multiplier=1.0

func _make(id: String, color: Color, rough: float, metallic: float = 0.0, tex: String = "") -> void:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	mat.metallic = metallic
	if tex != "":
		mat.albedo_texture = load("res://assets/ship/%s.png" % tex)
		mat.uv1_triplanar = true
		mat.uv1_world_triplanar = true
		mat.uv1_scale = Vector3(.70,.70,.70)
		if quality != Q.LOW:
			mat.normal_enabled = true
			mat.normal_texture = preload("res://scripts/night_surface_detail.gd").grain()
			mat.normal_scale = .14 if id in ["marble","marble_dark"] else .24

		if id == "marble" or id == "marble_dark":
			mat.clearcoat_enabled = true
			mat.clearcoat = .65
			mat.clearcoat_roughness = .18
	mats[id]=mat

func _part(pos: Vector3, size: Vector3, mat: String, mesh: Mesh, angle: float = 0) -> void:
	var key := "%s/%s/%d" % [zone,mat,mesh.get_instance_id()]
	if not geometry.has(key):
		geometry[key] = {"mesh":mesh,"material":mats[mat],"transforms":[],"zone":zone}
	var tr := Transform3D(Basis(Vector3.UP,angle).scaled(size),pos)
	geometry[key].transforms.append(tr)

func _box(pos: Vector3, size: Vector3, mat: String, collision: bool = false, nav: bool = true) -> void:
	_part(pos,size,mat,structure)
	if collision:
		var shape := CollisionShape3D.new()
		var sh := BoxShape3D.new()
		sh.size = size
		shape.shape = sh
		shape.position = pos
		solid.add_child(shape)
		if nav and pos.y-size.y*.5<1.7 and pos.y+size.y*.5>.21:
			blocked.append(Rect2(Vector2(pos.x-size.x*.5-.45,pos.z-size.z*.5-.45),Vector2(size.x+.9,size.z+.9)))

func _pole(pos: Vector3,size: Vector3,mat: String) -> void:
	_part(pos,size,mat,column)

func _ring(pos: Vector3,size: Vector3,mat: String) -> void:
	_part(pos,size,mat,ring)

func _flush() -> void:
	for key in geometry:
		var row: Dictionary = geometry[key]
		var mesh := row.mesh.duplicate() as Mesh
		mesh.set("material", row.material)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = mesh
		mm.instance_count = row.transforms.size()
		for i in range(mm.instance_count):
			mm.set_instance_transform(i,row.transforms[i])
		var visual := MultiMeshInstance3D.new()
		visual.name = "Batch_"+key.replace("/","_")
		visual.multimesh = mm
		visual.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if quality == Q.LOW else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		root.add_child(visual)

func _sign(caption: String, pos: Vector3, yaw := 0.0, size := 38) -> void:
	var plate := Label3D.new()
	plate.text = caption
	plate.font_size = size
	plate.pixel_size = .009
	plate.modulate = Color("#fff0cd")
	plate.outline_size = 5
	plate.outline_modulate = Color("#152638")
	plate.position = pos
	plate.rotation.y = yaw
	root.add_child(plate)

func _lamp(pos: Vector3, warm := true, power := 1.4, radius := 8.0) -> void:
	var lamp := OmniLight3D.new()
	lamp.position = pos
	lamp.light_color = Color("#ffdeac") if warm else Color("#9cd6f6")
	lamp.light_energy = power
	lamp.omni_range = radius
	lamp.omni_attenuation = 1.05
	lamp.shadow_enabled = false
	root.add_child(lamp)
	m._power_lights.append(lamp)

func _door_x(x: float,z: float,width := 1.8,h := 2.65) -> void:
	# Open door in an X-normal wall: trim surrounds actual passage.
	for s in [-1,1]:
		_box(Vector3(x,h*.5,z+s*width*.5),Vector3(.28,h,.13),"brass")
	_box(Vector3(x,h,z),Vector3(.28,.16,width),"brass")

func _door_z(x: float,z: float,width := 3.0,h := 2.65) -> void:
	for s in [-1,1]:
		_box(Vector3(x+s*width*.5,h*.5,z),Vector3(.13,h,.28),"brass")
	_box(Vector3(x,h,z),Vector3(width,.16,.28),"brass")

func _atrium() -> void:
	zone="atrium"
	_box(Vector3(0,.015,0),Vector3(18,.030,21),"marble")
	_box(Vector3(0,.049,3.6),Vector3(3.1,.019,9.0),"carpet")
	for x in range(-8,9,2):
		_box(Vector3(x,.032,0),Vector3(.026,.008,20),"marble_dark")
	for z in range(-10,11,2):
		_box(Vector3(0,.032,z),Vector3(18,.008,.026),"marble_dark")
	_box(Vector3(-8,.042,0),Vector3(.7,.016,20),"marble_dark")
	_box(Vector3(8,.042,0),Vector3(.7,.016,20),"marble_dark")
	for s in [-1,1]:
		# Panoramic glass between brass-framed architectural columns; open access from both sides.
		for z in [-8,-5,5,8]:
			_box(Vector3(s*9,3.25,z),Vector3(.3,6.5,2.8),"glass",true)
			_box(Vector3(s*9,3.2,z-1.45),Vector3(.42,6.4,.16),"brass")
		for z in [-9,-3,3,9]:
			_pole(Vector3(s*8.5,3.1,z),Vector3(.55,6.2,.55),"marble_dark")
			_pole(Vector3(s*8.5,.12,z),Vector3(.9,.25,.9),"brass")
			_pole(Vector3(s*8.5,6.05,z),Vector3(.9,.25,.9),"brass")
		# Walkable side gallery. 13 steps rise to the actual upper deck with rails.
		_box(Vector3(s*5.65,3.15,-5.9),Vector3(4.45,.32,9.0),"white",true,false)
		_box(Vector3(s*3.48,3.75,-5.9),Vector3(.14,.95,9),"glass",true,false)
		_box(Vector3(s*3.48,4.24,-5.9),Vector3(.18,.14,9),"brass")
		for i in range(17):
			var y: float = (i+1)*.194
			var z: float = 4.6-i*.40
			_box(Vector3(s*5.65,y*.5,z),Vector3(2.6,y,.42),"marble_dark",false,false)
			_box(Vector3(s*5.65,y+.018,z),Vector3(2.66,.045,.425),"marble")
			_box(Vector3(s*5.65,y+.045,z+.175),Vector3(2.68,.033,.063),"brass")
			if i%3==0:
				for k in [-1,1]:
					_pole(Vector3(s*5.65+k*1.40,y+.48,z),Vector3(.095,.95,.095),"brass")
		var ramp := CollisionShape3D.new()
		var ramp_box := BoxShape3D.new()
		ramp_box.size=Vector3(2.62,.25,7.42)
		ramp.shape=ramp_box
		ramp.position=Vector3(s*5.65,1.54,1.4)
		ramp.rotation.x=atan2(3.2,6.8)
		solid.add_child(ramp)
		# Collision safety in the gallery, stairs sides only; separate visible diagonal railing.
		for k in [-1,1]:
			var handrail := MeshInstance3D.new()
			var mesh := CylinderMesh.new()
			mesh.top_radius=.07
			mesh.bottom_radius=.07
			mesh.radial_segments=12
			var a := Vector3(s*5.65+k*1.40,1.1,4.8)
			var b := Vector3(s*5.65+k*1.40,4.18,-2.0)
			mesh.height=a.distance_to(b)
			mesh.material=mats.brass
			handrail.mesh=mesh
			handrail.position=(a+b)*.5
			handrail.quaternion=Quaternion(Vector3.UP,(b-a).normalized())
			root.add_child(handrail)
	_box(Vector3(0,3.15,-9.6),Vector3(17.6,.32,2),"white",true,false)
	_box(Vector3(0,3.82,-8.6),Vector3(8.7,1,.14),"glass",true,false)
	_box(Vector3(0,4.35,-8.6),Vector3(8.9,.12,.18),"brass")
	_box(Vector3(0,6.65,0),Vector3(18.5,.4,21.5),"white",true,false)
	for z in [-8,-4,0,4,8]:
		_box(Vector3(0,6.38,z),Vector3(18,.18,.24),"wood")
		_box(Vector3(0,6.31,z),Vector3(15,.07,.14),"brass")
		for x in [-7,7]:
			_box(Vector3(x,6.24,z),Vector3(1.2,.13,1.2),"light")
	# Original chandelier: layered rings, suspended pendants and warm illumination.
	for z in [-4,4]:
		_pole(Vector3(0,5.7,z),Vector3(.10,1.5,.10),"brass")
		_ring(Vector3(0,5.00,z),Vector3(2.9,.24,2.9),"brass")
		_ring(Vector3(0,4.64,z),Vector3(1.8,.17,1.8),"brass")
		for i in range(16 if quality>Q.LOW else 8):
			var a := TAU*i/(16 if quality>Q.LOW else 8)
			var x := cos(a)*1.22
			var zz: float = sin(a)*1.22+float(z)
			_pole(Vector3(x,4.87,zz),Vector3(.11,.38,.11),"light")
		_lamp(Vector3(0,4.0,z),true,2.4,11.0)
	_box(Vector3(0,.55,-7.6),Vector3(4.2,1.1,.85),"wood",true)
	_box(Vector3(0,1.14,-7.6),Vector3(4.45,.13,1.00),"marble_dark")
	_box(Vector3(0,.49,-7.14),Vector3(3.9,.76,.055),"wall")
	_box(Vector3(0,.87,-7.08),Vector3(3.95,.085,.055),"brass")
	_sign("RESEPSİYON",Vector3(0,.56,-7.04),0,31)
	for x in [-1.65,1.65]:
		_pole(Vector3(x,1.26,-7.6),Vector3(.12,.28,.12),"brass")
		_pole(Vector3(x,1.45,-7.6),Vector3(.34,.24,.34),"light")
	_sign("MAVİ UFUK  •  ATRİYUM",Vector3(0,5.5,-9.4),0,51)
	_sign("KABİNLER  ›",Vector3(0,3.1,10.45),PI,38)
	_sign("RESTORAN  ›",Vector3(0,3.06,-10.45),0,38)
	for x in [-3.9,3.9]:
		_box(Vector3(x,.42,7.6),Vector3(2.15,.84,.92),"velvet",true)
		_box(Vector3(x,.83,8.05),Vector3(2.15,.92,.2),"wood")
		_box(Vector3(x,.73,7.6),Vector3(1.90,.22,.75),"cream")
		_pole(Vector3(x,0.34,5.9),Vector3(.72,.68,.72),"brass")
		_pole(Vector3(x,.71,5.9),Vector3(1.12,.1,1.12),"marble_dark")

func _cabins() -> void:
	zone="cabins"
	_box(Vector3(0,.02,20.2),Vector3(18.3,.04,19.5),"carpet")
	_box(Vector3(0,2.97,20.1),Vector3(18.7,.30,20),"white",true,false)
	for s in [-1,1]:
		# A long 4 m corridor with 4 cabins on each side, every doorway is traversable.
		for i in range(4):
			var zz: float=12.9+i*4.5
			_box(Vector3(s*9.2,.36,zz),Vector3(.25,.72,4.5),"white",true)
			_box(Vector3(s*9.2,2.51,zz),Vector3(.25,.65,4.5),"white",true)
			_box(Vector3(s*9.2,1.45,zz),Vector3(.20,1.46,1.8),"glass",true)
			for t in [-1,1]:
				_box(Vector3(s*9.2,1.45,zz+t*1.57),Vector3(.25,1.46,1.35),"wall",true)
		for i in range(4):
			var z: float = 12.9+i*4.5
			var x: float = s*5.75
			_box(Vector3(s*2.22,1.37,z-1.37),Vector3(.25,2.74,.95),"wall",true)
			_box(Vector3(s*2.07,.75,z-1.37),Vector3(.065,1.35,.92),"wood")
			_box(Vector3(s*2.22,1.37,z+1.37),Vector3(.25,2.74,.95),"wall",true)
			_box(Vector3(s*2.07,.75,z+1.37),Vector3(.065,1.35,.92),"wood")
			_box(Vector3(s*2.22,2.63,z),Vector3(.28,.3,1.85),"wood",true,false)
			_door_x(s*2.22,z)
			_box(Vector3(s*5.76,1.38,z-2.17),Vector3(7.0,2.76,.18),"wall",true)
			if i==3:
				_box(Vector3(s*5.76,1.38,z+2.17),Vector3(7.0,2.76,.18),"wall",true)
			_box(Vector3(x+s*.65,.32,z+.95),Vector3(2.2,.64,1.65),"wood",true)
			_box(Vector3(x+s*.65,.71,z+.95),Vector3(2.2,.18,1.65),"linen")
			_box(Vector3(x+s*.20,.815,z+.95),Vector3(1.25,.07,1.66),"velvet")
			_box(Vector3(x+s*.85,.85,z+.95),Vector3(.28,.06,1.66),"cream")
			_box(Vector3(x+s*1.44,.86,z+.64),Vector3(.49,.15,.63),"cream")
			_box(Vector3(x+s*1.44,.86,z+1.26),Vector3(.49,.15,.63),"cream")
			_box(Vector3(x+s*1.80,.7,z+.95),Vector3(.16,1.4,1.8),"wood")
			_box(Vector3(x+s*1.40,1.05,z-1.03),Vector3(.65,.14,.72),"wood")
			_pole(Vector3(x+s*1.4,1.36,z-1.03),Vector3(.095,.53,.095),"brass")
			_pole(Vector3(x+s*1.4,1.66,z-1.03),Vector3(.30,.29,.30),"light")
			_box(Vector3(s*2.36,.10,z),Vector3(.27,.20,4.5),"wood")
			_box(Vector3(x-s*1.0,.78,z-1.25),Vector3(1.15,1.56,.64),"wood",true)
			_box(Vector3(s*9.05,1.45,z),Vector3(.08,1.49,1.84),"glass")
			_box(Vector3(s*9.04,2.21,z),Vector3(.12,.1,1.8),"brass")
			_box(Vector3(s*9.04,.69,z),Vector3(.12,.10,1.8),"brass")
			_box(Vector3(s*8.7,2.68,z),Vector3(.32,.16,1.05),"light")
			_box(Vector3(s*2.1,2.3,z-1.38),Vector3(.06,.24,.55),"blue_light")
			_sign("6%02d" % (i+1 if s==-1 else i+5),Vector3(s*2.04,2.28,z-1.37),-PI*.5*s,18)
			_box(Vector3(0,2.77,z),Vector3(1.05,.12,.40),"light")
			if i%2==0:
				_lamp(Vector3(0,2.38,z),true,1.4,5.3)
				if quality>=Q.MEDIUM:
					_lamp(Vector3(s*6.4,2.45,z),true,1.1,3.5)
	_box(Vector3(0,.041,20),Vector3(.04,.008,19),"brass")
	_sign("GÜVERTE 06",Vector3(0,2.58,28.6),0,38)

func _restaurant() -> void:
	zone="restaurant"
	_box(Vector3(0,.018,-20),Vector3(24,.035,19),"marble_dark")
	_box(Vector3(0,3.48,-20),Vector3(24,.32,19),"white",true,false)
	for s in [-1,1]:
		for z in [-25,-20,-15]:
			_box(Vector3(s*12,1.65,z),Vector3(.23,3.3,4.55),"glass",true)
			_box(Vector3(s*12,1.65,z-2.37),Vector3(.4,3.3,.16),"brass")
		_box(Vector3(s*11.95,.2,-20),Vector3(.36,.4,19),"wood",true)
	# Main doors through bulkhead, restaurant accessible along central spine.
	for x in [-8.1,8.1]:
		_box(Vector3(x,1.65,-10.8),Vector3(7.7,3.3,.22),"wood",true)
	_door_z(0,-10.8,8.4,3.0)
	# Original tables, seat upholstery, lamps and plates.
	for x in [-7.3,-3.8,3.8]:
		for z in [-15.2,-21.0,-25.5]:
			_pole(Vector3(x,.37,z),Vector3(.22,.74,.22),"steel")
			_pole(Vector3(x,.10,z),Vector3(.65,.12,.65),"steel")
			_pole(Vector3(x,.78,z),Vector3(2.0,.10,2.0),"cream")
			_pole(Vector3(x,.68,z),Vector3(1.98,.14,1.98),"cream")
			for zz in [-.65,.65]:
				_pole(Vector3(x+.48,.84,z+zz),Vector3(.27,.028,.27),"white")
				_pole(Vector3(x-.48,.84,z+zz),Vector3(.27,.028,.27),"white")
			for side in [-1,1]:
				_box(Vector3(x+side*1.08,.43,z),Vector3(.65,.20,.69),"velvet")
				_box(Vector3(x+side*1.39,.78,z),Vector3(.13,.76,.72),"wood")
				_box(Vector3(x+side*1.30,.82,z),Vector3(.14,.47,.57),"velvet")
				for dx in [-.24,.24]:
					for dz in [-.25,.25]:
						_pole(Vector3(x+side*1.08+dx,.20,z+dz),Vector3(.085,.40,.085),"wood")
			_pole(Vector3(x,3.2,z),Vector3(.055,.4,.055),"brass")
			_pole(Vector3(x,3.02,z),Vector3(.65,.35,.65),"light")
			# collision for tables; floor remains accessible along lanes.
			var sh := CollisionShape3D.new()
			var b := BoxShape3D.new()
			b.size=Vector3(1.6,1.1,1.6)
			sh.shape=b
			sh.position=Vector3(x,.55,z)
			solid.add_child(sh)
			blocked.append(Rect2(Vector2(x-1.25,z-1.25),Vector2(2.5,2.5)))
			if quality==Q.MEDIUM and x==3.8 and z != -25.5:
				_lamp(Vector3(x,2.7,z),true,1.6,6)
	for z in [-16,-23]:
		_lamp(Vector3(0,2.75,z),true,2.1,9)
	# Full panoramic rear window wall with a true walkable central opening.
	for s in [-1,1]:
		for x in [3.5,6.3,9.1]:
			var at: float=s*x
			_box(Vector3(at,.45,-29.5),Vector3(2.8,.90,.24),"wood",true)
			_box(Vector3(at,1.92,-29.5),Vector3(2.8,2.04,.17),"glass",true)
			_box(Vector3(at,3.16,-29.5),Vector3(2.8,.48,.25),"white",true,false)
			_box(Vector3(at+s*1.38,1.88,-29.5),Vector3(.12,2.10,.25),"brass")
	_door_z(0,-29.5,4.2,3.15)
	# Food preparation area with service opening, appliances and counter ledge.
	_box(Vector3(7.32,1.65,-18.7),Vector3(.24,3.3,10.0),"wall",true)
	_box(Vector3(7.32,.95,-26.1),Vector3(.24,1.9,2.9),"steel",true)
	_sign("MUTFAK",Vector3(7.05,2.6,-24.8),-PI*.5,35)
	_box(Vector3(9.7,.46,-28.0),Vector3(3.9,.92,.92),"steel",true)
	_box(Vector3(9.7,.97,-28.0),Vector3(4.0,.10,1.05),"white")
	_box(Vector3(10.7,2.2,-28.55),Vector3(1.7,.65,.52),"steel")
	_box(Vector3(10.9,.95,-21.1),Vector3(1.3,1.9,1.2),"steel",true)
	_box(Vector3(10.2,1.25,-20.35),Vector3(1.6,.14,.16),"black")
	_box(Vector3(11.35,.95,-25.8),Vector3(.7,1.9,2.8),"steel",true)
	_box(Vector3(10.98,1.28,-25.8),Vector3(.11,.07,2.6),"black")
	for z in [-27.5,-26.65,-25.8]:
		_pole(Vector3(9.0,1.04,z),Vector3(.36,.07,.36),"black")
		_pole(Vector3(9.0,1.09,z),Vector3(.30,.04,.30),"steel")
	_box(Vector3(9.65,2.4,-28.3),Vector3(3.65,.09,.6),"steel")
	_box(Vector3(8.9,3.14,-24.5),Vector3(2.8,.13,.45),"light")
	_lamp(Vector3(9.3,2.8,-25.0),false,1.7,4.6)
	_sign("UFUK RESTORANI",Vector3(0,3.09,-28.8),0,45)

func _deck() -> void:
	zone="deck"
	# Pool-free recreation deck with visible benches, safety rings and enclosed rescue craft.
	for s in [-1,1]:
		for z in [-1.5,10,25,32]:
			_box(Vector3(s*13.0,.48,z),Vector3(1.3,.24,1.5),"wood",true)
			_box(Vector3(s*13.6,.88,z),Vector3(.16,.68,1.5),"wood")
			_box(Vector3(s*13.0,.62,z-.68),Vector3(1.30,.08,.12),"brass")
			_box(Vector3(s*13.0,.62,z+.68),Vector3(1.30,.08,.12),"brass")
			_pole(Vector3(s*13.0,.22,z-.5),Vector3(.17,.45,.17),"steel")
			_pole(Vector3(s*13.0,.22,z+.5),Vector3(.17,.45,.17),"steel")
			_ring(Vector3(s*14.4,.72,z+1),Vector3(.8,.12,.8),"orange")
		for z in [-5,8]:
			_box(Vector3(s*13.7,4.35,z),Vector3(.22,1.7,.33),"steel")
			_box(Vector3(s*12.8,5.2,z),Vector3(2.0,.25,.28),"white")
			_lifeboat(Vector3(s*13.1,3.25,z))
		_lamp(Vector3(s*12.6,2.6,29),false,1.25,8.0)
	_box(Vector3(0,.54,33.5),Vector3(4,1.08,.65),"wood",true)
	_sign("MAVİ UFUK",Vector3(0,1.3,33.06),0,43)
	_sign("AÇIK GÜVERTE",Vector3(0,2.66,30.5),PI,34)

func _lifeboat(pos: Vector3) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array[PackedVector3Array]=[]
	for i in range(9):
		var t:= float(i)/8.0
		var width:= .94*pow(sin(PI*t),.5)+.12
		var arr:=PackedVector3Array()
		for j in range(12):
			var a:=TAU*j/12.0
			arr.append(Vector3(cos(a)*width, sin(a)*.64, (t-.5)*4.4))
		rings.append(arr)
	for i in range(8):
		for j in range(12):
			var k: int=(j+1)%12
			for v in [rings[i][j],rings[i+1][k],rings[i+1][j],rings[i][j],rings[i][k],rings[i+1][k]]:
				st.add_vertex(v)
	st.generate_normals()
	var mesh:=st.commit()
	mesh.surface_set_material(0,mats.orange)
	var boat:=MeshInstance3D.new()
	boat.mesh=mesh
	boat.position=pos
	root.add_child(boat)
	_box(pos+Vector3(0,.48,0),Vector3(1.3,.53,2.5),"cream")
	for z in [-.7,0,.7]:
		for s in [-1,1]:
			_box(pos+Vector3(s*.66,.56,z),Vector3(.05,.26,.48),"window")

func _ocean() -> void:
	var ocean:=MeshInstance3D.new()
	ocean.name="AçıkDeniz"
	var mesh:=PlaneMesh.new()
	mesh.size=Vector2(320,320)
	mesh.subdivide_width=48
	mesh.subdivide_depth=48
	ocean.mesh=mesh
	ocean.position.y=-4.0
	ocean.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var material:=ShaderMaterial.new()
	material.shader=load("res://shaders/ship_ocean.gdshader")
	ocean.material_override=material
	root.add_child(ocean)
	var world := m.get_node("WorldEnvironment") as WorldEnvironment
	var env := world.environment.duplicate() as Environment
	world.environment=env
	env.fog_enabled=false
	env.ambient_light_color=Color("#a1b1c3")
	env.ambient_light_energy=.65
	env.tonemap_exposure=1.05
	var moon:=m.get_node("Moonlight") as DirectionalLight3D
	moon.light_energy=.42
	moon.light_color=Color("#b5daf9")

func _navigation() -> void:
	paths.region=Rect2i(-14,-34,29,69)
	paths.cell_size=Vector2.ONE
	paths.diagonal_mode=AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
	paths.update()
	for z in range(-34,35):
		for x in range(-14,15):
			for r in blocked:
				if r.has_point(Vector2(x,z)):
					paths.set_point_solid(Vector2i(x,z))
					break

func _closest(p:Vector3)->Vector2i:
	var c:=Vector2i(clampi(roundi(p.x),-14,14),clampi(roundi(p.z),-34,34))
	if not paths.is_point_solid(c):return c
	for r in range(1,4):
		for z in range(-r,r+1):
			for x in range(-r,r+1):
				var a:=c+Vector2i(x,z)
				if paths.region.has_point(a) and not paths.is_point_solid(a):
					return a
	return c

func route(from:Vector3,to:Vector3)->Vector3:
	if from.y>1.1 or to.y>1.1:return Vector3.INF
	var a:=_closest(from)
	var b:=_closest(to)
	if paths.is_point_solid(a) or paths.is_point_solid(b):return Vector3.INF
	var epoch:=floori(float(Engine.get_physics_frames())/15.0)
	if cache_epoch!=epoch:
		cache_epoch=epoch
		route_cache.clear()
	var key:=Vector4i(a.x,a.y,b.x,b.y)
	var p: Array[Vector2i]
	if route_cache.has(key):
		p=route_cache[key]
	else:
		p=paths.get_id_path(a,b)
		route_cache[key]=p
	if p.size()<3:return Vector3.INF
	var next:=p[1]
	# Look ahead only on straight portions; a one-metre waypoint stalls allied movement.
	var direction:=p[1]-p[0]
	for i in range(2,mini(p.size(),5)):
		if p[i]-p[i-1]!=direction:break
		next=p[i]
	return Vector3(next.x,0,next.y)
