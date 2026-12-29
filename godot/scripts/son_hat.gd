extends Node3D
## İlk ikmalden tahliyeye kadar tek bir isteğe bağlı sivil yardım çağrısı.
## Ev sahibi süre, alarm ve skoru yönetir. İkmal her cihazda bir kez teslim edilir.
enum State { DORMANT, LIVE, RESCUED, EXPIRED }
const TIME_LIMIT := 90.0
const RADIUS := 2.6
const BLUE := Color("#52e5dd")
var state := State.DORMANT
var remaining := TIME_LIMIT
var charge := 0.0
var exposed := false
var receiving := false
var site := Vector3.ZERO
var _director: Node
var _paid := false
var _tick := 0.0
var _pulse := 0.0
var _last_beep := 0.0
var _lights: StandardMaterial3D
var _ring: MeshInstance3D
var _flash: MeshInstance3D
var _alarm := 0.0

func setup(d: Node) -> void:
	_director = d
	site = Vector3(13, 0, -2) if d.harbor else Vector3(-12, 0, -2)
	position = site
	_build_station()
	hide()
	set_process(false)

func _build_station() -> void:
	# Sahnedeki dokulu jeneratör, teleskopik anten, verici çemberi ve durum ışıkları.
	var box := (load("res://assets/gercek/parcalar/jenerator.glb") as PackedScene).instantiate() as Node3D
	box.rotation.y = PI * 0.5
	box.scale = Vector3.ONE * 0.64
	var body := StaticBody3D.new()
	var collider := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.79, 0.94, 1.62)
	collider.shape = shape
	collider.position.y = 0.48
	body.add_child(collider)
	body.collision_layer = 0
	body.name = "RadioBody"
	add_child(body)
	add_child(box)
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color("#445369")
	metal.metallic = 0.56
	metal.roughness = 0.41
	_lights = StandardMaterial3D.new()
	_lights.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_lights.albedo_color = BLUE
	_cylinder(0.045, 2.1, 1.05, metal)
	_cylinder(0.018, 0.78, 2.46, metal)
	_cylinder(0.072, 0.22, 2.0, _lights)
	_flash = _cylinder(0.044, 0.1, 2.87, _lights)
	_ring = MeshInstance3D.new()
	var ring := PlaneMesh.new()
	ring.size = Vector2.ONE * RADIUS * 2.0
	_ring.mesh = ring
	_ring.position.y = 0.038
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var shader := Shader.new()
	shader.code = """
shader_type spatial;
render_mode unshaded, cull_disabled, blend_add, depth_draw_never, shadows_disabled;
uniform vec3 tint = vec3(0.12, 0.88, 0.81);
uniform float fill = 0.0;
void fragment(){
	vec2 p = UV*2.0-1.0;
	float r = length(p);
	float a = atan(p.x, p.y+0.0001)*0.15915494+0.5;
	float dashed = step(0.20,fract(32.0*a));
	float beam = 1.0-smoothstep(0.005,0.022,abs(r-0.92));
	float progress = (1.0-smoothstep(0.008,0.025,abs(r-0.98)))*step(a,fill);
	float sweep = pow(max(0.0,1.0-fract(a-TIME*0.35)),5.0);
	ALBEDO = tint;
	ALPHA = (beam*dashed*0.78+progress+0.23*sweep*(1.0-smoothstep(0.75,0.93,r))+0.28*max(0.0,1.0-r*1.5));
}"""
	var mat := ShaderMaterial.new()
	mat.shader = shader
	_ring.material_override = mat
	add_child(_ring)

func _cylinder(r: float, h: float, y: float, mat: Material) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = r
	mesh.top_radius = r
	mesh.height = h
	mesh.radial_segments = 8
	mesh.rings = 0
	var item := MeshInstance3D.new()
	item.mesh = mesh
	item.material_override = mat
	item.position.y = y
	item.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(item)
	return item

func _process(delta: float) -> void:
	_pulse += delta
	_tick -= delta
	if _tick > 0:
		return
	_tick = 0.08
	_flash.visible = fmod(_pulse, 1.0) < 0.38
	var tint := Color("#ffb044") if exposed else BLUE
	_lights.albedo_color = tint * (0.86 + 0.14 * cos(_pulse * 5.0))
	var mat := _ring.material_override as ShaderMaterial
	mat.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	mat.set_shader_parameter("fill", charge)
	if _pulse > _last_beep + (1.2 if receiving else 5.0):
		_last_beep = _pulse
		Sfx.play_at("hit_tick", site + Vector3.UP * 1.5, -9.0, 15.0, 1.1 + charge * 0.5)

func _sync(old: int, silent := false) -> void:
	visible = state == State.LIVE
	set_process(visible)
	$RadioBody.set_deferred("collision_layer", 1 if visible else 0)
	if old == state or silent:
		return
	match state:
		State.LIVE:
			_director.say("EDA • 112", "Sığınaktan ses geliyor. Turkuaz vericinin yanında kal. Feneri söndür, devriyeyi buraya çekme.", 5.5)
		State.RESCUED:
			if _paid:
				return
			_paid = true
			for p in get_tree().get_nodes_in_group("player"):
				p.rifle_reserve += int(p.current_primary_size())
				p.add_first_aid(1)
				p._notify("SON HAT  •  +%d puan  /  +1 şarjör" % bonus())
			_director.say("EDA • 112", "Konumu aldım. Aileler feribota biniyor." if _director.harbor else "Sizi duyuyoruz. Sığınaktakiler arka kapıdan çıktı.", 4.0)
			Sfx.play("objective", -5.0)
		State.EXPIRED:
			_director.say("EDA • 112", "Sinyal kesildi. Ana göreve dön.", 2.5)

func bonus() -> int:
	return (600 if exposed else 900) if state == State.RESCUED else 0

func advance(delta: float) -> void:
	if state >= State.RESCUED:
		return
	var old := state
	if state == State.DORMANT:
		if _director.caches_found < 1 or _director.stage >= 2:
			return
		if _director._team_inside(site, 1.55):
			return
		state = State.LIVE
		_sync(old)
		return
	remaining = maxf(0.0, remaining - delta)
	if remaining <= 0.0 or _director.stage >= 2:
		state = State.EXPIRED
		_sync(old)
		return
	var people := get_tree().get_nodes_in_group("player")
	if NetworkManager.in_match:
		people.append_array(get_tree().get_nodes_in_group("teammates"))
	receiving = false
	var light := false
	for unit in people:
		if unit.dead or unit.is_queued_for_deletion() or unit.global_position.distance_squared_to(site) > RADIUS * RADIUS:
			continue
		receiving = true
		light = light or unit.flashlight_on
	# Konumda birden çok kişi bulunması hızı veya ödülü katlamaz.
	if not receiving:
		charge = maxf(0.0, charge - delta * 0.08)
		_alarm = 0.0
		return
	_alarm = _alarm + delta if light else 0.0
	if not exposed and _alarm >= 1.25:
		exposed = true
		for unit in get_tree().get_nodes_in_group("enemies"):
			if unit.has_method("investigate"):
				unit.investigate(site, 29.0)
		_director.say("EDA • 112", "Işığını gördüler. Vericiyi bırakma!", 2.5)
		Sfx.play_at("horn", site + Vector3.UP, -9.0, 36.0)
	charge = minf(1.0, charge + delta / (8.0 if light else 5.0))
	if charge >= 1.0:
		state = State.RESCUED
		_director.score += bonus()
		_sync(old)

func pack() -> PackedFloat32Array:
	return PackedFloat32Array([state, remaining, charge, int(exposed), int(receiving), _alarm])

func unpack(values: Variant, silent := false) -> void:
	if not (values is Array or values is PackedFloat32Array) or values.size() < 6:
		return
	var old := state
	var incoming := clampi(int(values[0]), State.DORMANT, State.EXPIRED)
	if incoming < state and not silent:
		return
	state = incoming as State
	remaining = clampf(float(values[1]), 0.0, TIME_LIMIT)
	charge = clampf(float(values[2]), 0.0, 1.0)
	exposed = int(values[3]) == 1
	receiving = int(values[4]) == 1
	_alarm = clampf(float(values[5]), 0.0, 1.25)
	if silent:
		_paid = state == State.RESCUED
	_sync(old, silent)

func status(p: Node3D) -> String:
	var meters := roundi(p.global_position.distance_to(site))
	if receiving:
		return "SON HAT   %d%%   •   %s" % [floori(100.0 * charge), "Feneri söndür" if p.flashlight_on and meters <= 3 else "Bağlanıyor"]
	return "SON HAT   •   %d m   /   %d sn" % [meters, ceili(remaining)]
