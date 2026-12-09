extends Node3D
## RESET NIGHT insan karakteri: prosedürel iskelet, deri giydirilmiş (skinned) gövde, kıyafet,
## maske ve silahlar; hızdan ve eylemlerden üretilen prosedürel animasyon.
## Dosya yolu, `archetype` ve `trigger_swing()` doğrulama betiğinin beklediği arabirimdir.

const KIT := preload("res://scripts/mesh_kit.gd")
const SHADER := preload("res://shaders/character.gdshader")

@export_enum("leader","vanguard","raider") var archetype := "leader"
@export var animated := true
## Saldırgan görünüm numarası; -1 = rastgele.
@export var variant := -1

const HIPS := 0
const SPINE := 1
const CHEST := 2
const NECK := 3
const HEAD := 4
const UARM_L := 5
const FARM_L := 6
const HAND_L := 7
const UARM_R := 8
const FARM_R := 9
const HAND_R := 10
const THIGH_L := 11
const SHIN_L := 12
const FOOT_L := 13
const THIGH_R := 14
const SHIN_R := 15
const FOOT_R := 16
const BONES := [
	["hips", -1, Vector3(0, 0.97, 0)],
	["spine", HIPS, Vector3(0, 0.11, 0)],
	["chest", SPINE, Vector3(0, 0.20, 0)],
	["neck", CHEST, Vector3(0, 0.24, 0)],
	["head", NECK, Vector3(0, 0.10, 0)],
	["upperarm_l", CHEST, Vector3(-0.185, 0.165, 0)],
	["forearm_l", UARM_L, Vector3(-0.035, -0.285, 0)],
	["hand_l", FARM_L, Vector3(-0.02, -0.255, 0)],
	["upperarm_r", CHEST, Vector3(0.185, 0.165, 0)],
	["forearm_r", UARM_R, Vector3(0.035, -0.285, 0)],
	["hand_r", FARM_R, Vector3(0.02, -0.255, 0)],
	["thigh_l", HIPS, Vector3(-0.095, -0.05, 0)],
	["shin_l", THIGH_L, Vector3(0, -0.43, 0)],
	["foot_l", SHIN_L, Vector3(0, -0.405, 0)],
	["thigh_r", HIPS, Vector3(0.095, -0.05, 0)],
	["shin_r", THIGH_R, Vector3(0, -0.43, 0)],
	["foot_r", SHIN_R, Vector3(0, -0.405, 0)],
]
const SWING_TIME := 0.45
const THROW_TIME := 0.55
const AIM_TIME := 0.85
const HIT_TIME := 0.3

static var _meshes := {}
static var _props := {}
static var _mat: ShaderMaterial
static var _mat_flash: ShaderMaterial

var skeleton: Skeleton3D
var body: MeshInstance3D
var look := {}
var crouch := false
var _rot: Array[Vector3] = []
var _gp: Array[Vector3] = []
var _time := 0.0
var _phase := 0.0
var _speed := 0.0
var _dir := 0.0
var _crouch_k := 0.0
var _swing := 0.0
var _aim := 0.0
var _recoil := 0.0
var _throw := 0.0
var _hit := 0.0
var _flash := 0.0
var _dead := false
var _death_t := 0.0
var _death_side := 0.0
var _base_y := 0.0
var _weapon: Node3D
var _gun: Node3D
var _bottle: Node3D
var _torch: Node3D
var _torch_lens: MeshInstance3D
var _torch_on := false
var _gun_back := Transform3D()
var _gun_aim := Transform3D()
var _has_melee := true

func _ready() -> void:
	_base_y = position.y
	_rot.resize(BONES.size())
	_gp.resize(BONES.size())
	for i in BONES.size():
		var parent: int = BONES[i][1]
		var offset: Vector3 = BONES[i][2]
		_gp[i] = offset if parent < 0 else _gp[parent] + offset
	look = _make_look()
	_build_rig()
	_pose_now()

# ------------------------------------------------------------------ görünüm

func _host_value(key: String, fallback: String) -> String:
	var host := get_parent()
	if host == null:
		return fallback
	var value: Variant = host.get(key)
	return fallback if value == null else str(value)

static func _c(hex: String) -> Color:
	return Color(hex)

func _make_look() -> Dictionary:
	var kind := _host_value("kind", "")
	var faction := _host_value("faction", "attack")
	var bulk := 1.0 if kind == "brute" else 0.0
	var L := {
		"skin": Color(0.72, 0.55, 0.44), "top": KIT.cloth(_c("#2a2b2f"), 0.9), "inner": KIT.cloth(_c("#4a4c50"), 0.9),
		"open": false, "pants": KIT.cloth(_c("#1f2a3d"), 0.85), "boots": KIT.cloth(_c("#2a1d15"), 0.55),
		"hair": KIT.cloth(_c("#120e0c"), 0.8), "hair_style": 1, "beard": 0, "hood": false, "hood_col": KIT.cloth(_c("#2a2b2f"), 0.9),
		"mask": -1, "vest": false, "vest_col": KIT.cloth(_c("#18191a"), 0.7), "pack": false, "cap": 0,
		"cap_col": KIT.cloth(_c("#1b1c1e"), 0.8), "gloves": Color(0, 0, 0, 0), "belt": KIT.cloth(_c("#1a120d"), 0.5),
		"armband": false, "weapon": "pipe", "gun_back": false, "bulk": bulk, "torch": false, "hoodie": false,
	}
	match archetype:
		"leader":
			L["top"] = KIT.cloth(_c("#3a2418"), 0.42)
			L["open"] = true
			L["inner"] = KIT.cloth(_c("#5b5d61"), 0.92)
			L["pants"] = KIT.cloth(_c("#26324a"), 0.82)
			L["boots"] = KIT.cloth(_c("#2b1c12"), 0.5)
			L["beard"] = 1
			L["pack"] = true
			L["weapon"] = "barbed_bat"
			L["gun_back"] = true
			L["torch"] = true
			L["key"] = "leader"
		"vanguard":
			L["top"] = KIT.cloth(_c("#3b3f2e"), 0.92)
			L["vest"] = true
			L["vest_col"] = KIT.cloth(_c("#22241f"), 0.75)
			L["pants"] = KIT.cloth(_c("#5c5340"), 0.9)
			L["skin"] = Color(0.62, 0.46, 0.36)
			L["cap"] = 2
			L["cap_col"] = KIT.cloth(_c("#202224"), 0.9)
			L["gloves"] = KIT.cloth(_c("#121314"), 0.6)
			L["beard"] = 2
			L["weapon"] = "axe"
			L["gun_back"] = true
			L["torch"] = true
			L["key"] = "vanguard"
		_:
			var v := variant if variant >= 0 else randi() % 8
			var rng := RandomNumberGenerator.new()
			rng.seed = 7919 * (v + 3) + (101 if faction == "defense" else 0)
			var skins := [Color(0.75, 0.58, 0.47), Color(0.62, 0.46, 0.35), Color(0.48, 0.34, 0.25), Color(0.80, 0.64, 0.54)]
			L["skin"] = skins[rng.randi() % skins.size()]
			if faction == "defense":
				# SAVUNMA milisleri: maskesiz, iş kıyafeti, yelek, kask/bere, turuncu kol bandı.
				var v4 := v % 4
				var tops := [_c("#33404f"), _c("#3e3a33"), _c("#2c3a30"), _c("#463126")]
				L["top"] = KIT.cloth(tops[v4], 0.88)
				L["pants"] = KIT.cloth([_c("#2a3036"), _c("#4a4436"), _c("#1f2733"), _c("#3b3b38")][rng.randi() % 4], 0.88)
				L["vest"] = v4 != 3
				L["vest_col"] = KIT.cloth([_c("#1d1f1c"), _c("#3a3a2c"), _c("#2a2d33")][rng.randi() % 3], 0.75)
				L["cap"] = [3, 2, 1, 3][v4]
				L["cap_col"] = KIT.cloth([_c("#3c4232"), _c("#1d1e20"), _c("#7a1d1d"), _c("#2e3324")][v4], 0.7)
				L["beard"] = rng.randi() % 3
				L["armband"] = true
				L["gloves"] = KIT.cloth(_c("#1a1a1a"), 0.65) if rng.randf() < 0.5 else Color(0, 0, 0, 0)
				L["weapon"] = ["axe", "pipe", "nail_bat", "machete"][v4]
				L["key"] = "militia%d" % v4
			else:
				# SALDIRI çetesi: kukuleta, maske, sokak kıyafeti.
				var tops := [_c("#1b1b1e"), _c("#2b2d22"), _c("#3d1616"), _c("#1a2030"), _c("#111113"), _c("#3a3a38"), _c("#4a2e1c"), _c("#26262a")]
				L["hoodie"] = true
				L["top"] = KIT.cloth(tops[v], 0.93)
				L["hood_col"] = L["top"]
				L["pants"] = KIT.cloth([_c("#1c2333"), _c("#121214"), _c("#2f2f24"), _c("#38383b")][rng.randi() % 4], 0.88)
				L["boots"] = KIT.cloth([_c("#151515"), _c("#2b1c12"), _c("#3a3a3a")][rng.randi() % 3], 0.6)
				L["mask"] = v % 6
				L["hood"] = rng.randf() < 0.7 or L["mask"] == 3
				L["vest"] = rng.randf() < 0.35
				L["vest_col"] = KIT.cloth(_c("#141515"), 0.7)
				L["gloves"] = KIT.cloth(_c("#111111"), 0.7) if rng.randf() < 0.6 else Color(0, 0, 0, 0)
				L["hair_style"] = 1 if rng.randf() < 0.7 else 0
				L["weapon"] = ["pipe", "machete", "nail_bat", "crowbar"][rng.randi() % 4]
				L["key"] = "raider%d" % v
	L["key"] = str(L["key"]) + ("_b" if bulk > 0.0 else "")
	return L

# ------------------------------------------------------------------ kurulum

func _build_rig() -> void:
	skeleton = Skeleton3D.new()
	skeleton.name = "Skeleton3D"
	add_child(skeleton)
	for i in BONES.size():
		skeleton.add_bone(str(BONES[i][0]))
	for i in BONES.size():
		var parent: int = BONES[i][1]
		if parent >= 0:
			skeleton.set_bone_parent(i, parent)
		skeleton.set_bone_rest(i, Transform3D(Basis(), BONES[i][2]))
	skeleton.reset_bone_poses()
	body = MeshInstance3D.new()
	body.name = "Body"
	var key := str(look["key"])
	if not _meshes.has(key):
		_meshes[key] = _build_mesh(look)
	body.mesh = _meshes[key]
	body.skin = skeleton.create_skin_from_rest_transforms()
	body.material_override = _material(false)
	skeleton.add_child(body)
	body.skeleton = NodePath("..")
	var hand_r := _attach("hand_r")
	_weapon = _prop_node(str(look["weapon"]))
	_weapon.transform = Transform3D(Basis(Vector3.RIGHT, -0.3), Vector3(0.0, -0.078, -0.012))
	hand_r.add_child(_weapon)
	if archetype == "leader" or archetype == "vanguard":
		_bottle = _prop_node("molotov")
		_bottle.transform = Transform3D(Basis(), Vector3(0.0, -0.08, -0.01))
		_bottle.visible = false
		hand_r.add_child(_bottle)
	if bool(look["gun_back"]):
		var chest := _attach("chest")
		_gun = _prop_node("shotgun")
		var back_dir := Vector3(-0.5, 0.86, 0.0).normalized()
		_gun_back = Transform3D(Basis.looking_at(back_dir, Vector3.BACK), Vector3(0.02, 0.0, 0.33 if bool(look["pack"]) else 0.19))
		_gun_aim = Transform3D(Basis(Vector3.RIGHT, -0.04), Vector3(0.11, 0.16, -0.33))
		_gun.transform = _gun_back
		chest.add_child(_gun)
	if bool(look["torch"]):
		var hand_l := _attach("hand_l")
		_torch = _prop_node("torch")
		_torch.transform = Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0.0, -0.06, -0.02))
		hand_l.add_child(_torch)
		_torch_lens = MeshInstance3D.new()
		var lens := SphereMesh.new()
		lens.radius = 0.024
		lens.height = 0.02
		var lens_mat := StandardMaterial3D.new()
		lens_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lens_mat.albedo_color = Color(2.4, 2.5, 2.7)
		_torch_lens.mesh = lens
		_torch_lens.material_override = lens_mat
		_torch_lens.position = Vector3(0, 0, -0.17)
		_torch.add_child(_torch_lens)
		set_flashlight(true)

func _attach(bone_name: String) -> BoneAttachment3D:
	var node := skeleton.get_node_or_null("At_" + bone_name) as BoneAttachment3D
	if node != null:
		return node
	node = BoneAttachment3D.new()
	node.name = "At_" + bone_name
	skeleton.add_child(node)
	node.bone_name = bone_name
	return node

func _prop_node(kind: String) -> MeshInstance3D:
	if not _props.has(kind):
		_props[kind] = _build_prop(kind)
	var node := MeshInstance3D.new()
	node.name = kind.capitalize().replace(" ", "")
	node.mesh = _props[kind]
	node.material_override = _material(false)
	return node

static func _material(flash: bool) -> ShaderMaterial:
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SHADER
		_mat_flash = ShaderMaterial.new()
		_mat_flash.shader = SHADER
		_mat_flash.set_shader_parameter("flash", 0.55)
	return _mat_flash if flash else _mat

# ------------------------------------------------------------------ eylemler

func trigger_swing() -> void:
	if _dead:
		return
	_swing = SWING_TIME
	_aim = 0.0
	_throw = 0.0

func trigger_bite() -> void:
	trigger_swing()

func trigger_shoot() -> void:
	if _dead:
		return
	_aim = AIM_TIME
	_recoil = 0.16
	_swing = 0.0

func trigger_throw() -> void:
	if _dead:
		return
	_throw = THROW_TIME
	_aim = 0.0
	_swing = 0.0

func trigger_hit() -> void:
	if _dead:
		return
	_hit = HIT_TIME
	_flash = 0.09
	if is_instance_valid(body):
		body.material_override = _material(true)

func set_flashlight(on: bool) -> void:
	_torch_on = on
	if is_instance_valid(_torch_lens):
		_torch_lens.visible = on

func play_death() -> void:
	if _dead:
		return
	_dead = true
	_death_t = 0.0
	_death_side = randf_range(-0.35, 0.35)
	_swing = 0.0
	_aim = 0.0
	_throw = 0.0

func is_busy() -> bool:
	return _swing > 0.0 or _throw > 0.0

## Namlu ucu (dünya koordinatı, -Z atış yönü). Silah yoksa sağ el.
func muzzle_transform() -> Transform3D:
	if is_instance_valid(_gun):
		return _gun.global_transform * Transform3D(Basis(), Vector3(0.0, 0.018, -0.7))
	if is_instance_valid(_weapon):
		return _weapon.global_transform
	return global_transform

# ------------------------------------------------------------------ animasyon

func _process(delta: float) -> void:
	if skeleton == null:
		return
	if _flash > 0.0:
		_flash -= delta
		if _flash <= 0.0 and is_instance_valid(body):
			body.material_override = _material(false)
	if not animated:
		return
	_time += delta
	_swing = maxf(0.0, _swing - delta)
	_aim = maxf(0.0, _aim - delta)
	_recoil = maxf(0.0, _recoil - delta)
	_throw = maxf(0.0, _throw - delta)
	_hit = maxf(0.0, _hit - delta)
	var vel := Vector3.ZERO
	var host := get_parent() as CharacterBody3D
	if host != null and not _dead:
		vel = host.global_transform.basis.orthonormalized().inverse() * host.velocity
	vel.y = 0.0
	var spd := vel.length()
	_speed = lerpf(_speed, spd, 1.0 - exp(-9.0 * delta))
	if spd > 0.2:
		_dir = lerp_angle(_dir, atan2(vel.x, -vel.z), 1.0 - exp(-10.0 * delta))
	_crouch_k = move_toward(_crouch_k, 1.0 if crouch and not _dead else 0.0, delta * 4.0)
	_pose(delta)

func _pose_now() -> void:
	_pose(0.0)

func _pose(delta: float) -> void:
	for i in _rot.size():
		_rot[i] = Vector3.ZERO
	var hips_pos := Vector3.ZERO
	var run_t := smoothstep(3.0, 6.2, _speed)
	var move_t := smoothstep(0.08, 0.9, _speed)
	var cycle := lerpf(1.35, 2.3, run_t)
	if float(look.get("bulk", 0.0)) > 0.0:
		cycle *= 0.85
	_phase = fmod(_phase + TAU * _speed * delta / cycle, TAU * 64.0)
	var s := sin(_phase)
	var c := cos(_phase)
	var ca := cos(_dir)
	var sa := sin(_dir)
	var back_k := 1.0 if ca >= -0.2 else -1.0
	var leg_amp := lerpf(0.42, 0.8, run_t) * move_t
	var knee_amp := lerpf(0.75, 1.4, run_t) * move_t
	_rot[THIGH_L] = Vector3(leg_amp * s * ca, 0.0, leg_amp * s * sa * 0.55 - 0.03)
	_rot[THIGH_R] = Vector3(-leg_amp * s * ca, 0.0, -leg_amp * s * sa * 0.55 + 0.03)
	_rot[SHIN_L] = Vector3(-(0.05 + knee_amp * maxf(0.0, c * back_k)), 0.0, 0.0)
	_rot[SHIN_R] = Vector3(-(0.05 + knee_amp * maxf(0.0, -c * back_k)), 0.0, 0.0)
	_rot[FOOT_L] = Vector3(-(_rot[THIGH_L].x + _rot[SHIN_L].x) * 0.65, 0.0, 0.0)
	_rot[FOOT_R] = Vector3(-(_rot[THIGH_R].x + _rot[SHIN_R].x) * 0.65, 0.0, 0.0)
	hips_pos.y = (absf(c) - 0.6) * lerpf(0.03, 0.06, run_t) * move_t
	var lean := lerpf(0.05, 0.26, run_t) * move_t
	_rot[HIPS] = Vector3(0.0, 0.13 * s * move_t * ca, -0.045 * s * move_t)
	_rot[SPINE] = Vector3(-lean * ca, -0.07 * s * move_t, lean * sa * 0.35)
	_rot[CHEST] = Vector3(0.0, -0.09 * s * move_t * ca, 0.0)
	_rot[NECK] = Vector3(lean * 0.55 * ca, 0.0, 0.0)
	_rot[HEAD] = Vector3(lean * 0.25, 0.04 * s * move_t, 0.0)
	var arm_amp := lerpf(0.32, 0.85, run_t) * move_t
	var elbow := lerpf(0.16, 1.25, run_t)
	_rot[UARM_L] = Vector3(-arm_amp * s * ca, 0.0, -0.11)
	_rot[FARM_L] = Vector3(elbow + 0.18 * maxf(0.0, -s) * move_t, 0.0, 0.0)
	_rot[UARM_R] = Vector3(arm_amp * s * ca, 0.0, 0.11)
	_rot[FARM_R] = Vector3(elbow + 0.18 * maxf(0.0, s) * move_t, 0.0, 0.0)
	# Nefes, ağırlık aktarma, etrafa bakınma.
	var idle := 1.0 - move_t
	var breath := sin(_time * 1.8)
	_rot[CHEST].x += 0.022 * breath * idle
	_rot[UARM_L].z -= 0.025 * breath * idle
	_rot[UARM_R].z += 0.025 * breath * idle
	_rot[HIPS].z += 0.03 * sin(_time * 0.55) * idle
	_rot[SPINE].z -= 0.022 * sin(_time * 0.55) * idle
	_rot[HEAD].y += 0.16 * sin(_time * 0.37) * idle
	if archetype == "raider":
		# Saldırgan duruşu: öne eğik omuzlar, dik kafa.
		_rot[CHEST].x -= 0.1
		_rot[NECK].x += 0.06
		_rot[HEAD].x += 0.05
		_rot[UARM_L].z -= 0.06
	# Yakın dövüş silahı hazır tutuluyor.
	var hold := Vector3(0.3 + arm_amp * s * ca * 0.25, 0.0, 0.17)
	var hold_fa := lerpf(1.05, 1.3, run_t)
	_rot[UARM_R] = hold
	_rot[FARM_R] = Vector3(hold_fa, -0.2, 0.0)
	_rot[HAND_R] = Vector3(-0.15, 0.0, 0.0)
	if _torch_on and is_instance_valid(_torch):
		_rot[UARM_L] = Vector3(0.38 - arm_amp * s * ca * 0.12, 0.0, -0.05)
		_rot[FARM_L] = Vector3(1.12, 0.12, 0.0)
		_rot[HAND_L] = Vector3(0.0, 0.0, 0.0)
	_actions(hold, hold_fa)
	if _crouch_k > 0.0:
		var k := smoothstep(0.0, 1.0, _crouch_k)
		_rot[THIGH_L] = _rot[THIGH_L].lerp(Vector3(1.35, 0.0, -0.12), k)
		_rot[SHIN_L] = _rot[SHIN_L].lerp(Vector3(-2.2, 0.0, 0.0), k)
		_rot[FOOT_L] = _rot[FOOT_L].lerp(Vector3(0.85, 0.0, 0.0), k)
		_rot[THIGH_R] = _rot[THIGH_R].lerp(Vector3(0.25, 0.0, 0.1), k)
		_rot[SHIN_R] = _rot[SHIN_R].lerp(Vector3(-1.75, 0.0, 0.0), k)
		_rot[FOOT_R] = _rot[FOOT_R].lerp(Vector3(-0.1, 0.0, 0.0), k)
		_rot[SPINE] = _rot[SPINE].lerp(Vector3(-0.35, 0.0, 0.0), k)
		_rot[UARM_L] = _rot[UARM_L].lerp(Vector3(0.9 + 0.15 * sin(_time * 7.0), 0.0, 0.1), k)
		_rot[FARM_L] = _rot[FARM_L].lerp(Vector3(0.35, 0.0, 0.0), k)
		hips_pos.y = lerpf(hips_pos.y, -0.42, k)
		hips_pos.z = lerpf(hips_pos.z, 0.12, k)
	if _hit > 0.0:
		var hk := sin((1.0 - _hit / HIT_TIME) * PI)
		_rot[SPINE].x += 0.12 * hk
		_rot[CHEST].x += 0.26 * hk
		_rot[HEAD].x += 0.3 * hk
		_rot[UARM_L].z -= 0.25 * hk
		_rot[UARM_R].z += 0.15 * hk
		hips_pos.z += 0.04 * hk
	if _dead:
		_death_pose(delta, hips_pos)
		return
	_apply(hips_pos)

func _actions(hold: Vector3, hold_fa: float) -> void:
	if _swing > 0.0:
		var p := 1.0 - _swing / SWING_TIME
		var twist := 0.0
		var ua := hold
		var fa := hold_fa
		var hand := -0.15
		var windup := Vector3(2.6, 0.0, 0.55)
		var strike := Vector3(0.7, 0.0, 0.1)
		if p < 0.35:
			var k := smoothstep(0.0, 0.35, p)
			twist = lerpf(0.0, -0.5, k)
			ua = hold.lerp(windup, k)
			fa = lerpf(hold_fa, 1.5, k)
		elif p < 0.62:
			var k := smoothstep(0.35, 0.62, p)
			twist = lerpf(-0.5, 0.75, k)
			ua = windup.lerp(strike, k)
			fa = lerpf(1.5, 0.25, k)
			hand = lerpf(-0.15, -0.6, k)
		else:
			var k := smoothstep(0.62, 1.0, p)
			twist = lerpf(0.75, 0.0, k)
			ua = strike.lerp(hold, k)
			fa = lerpf(0.25, hold_fa, k)
			hand = lerpf(-0.6, -0.15, k)
		_rot[CHEST].y += twist * 0.6
		_rot[SPINE].y += twist * 0.35
		_rot[HIPS].y += twist * 0.15
		_rot[UARM_R] = ua
		_rot[FARM_R] = Vector3(fa, 0.0, 0.0)
		_rot[HAND_R] = Vector3(hand, 0.0, 0.0)
		if not _torch_on:
			_rot[UARM_L] = Vector3(0.35 + 0.4 * sin(p * PI), 0.0, -0.25)
			_rot[FARM_L] = Vector3(0.9, 0.0, 0.0)
	if _throw > 0.0 and is_instance_valid(_bottle):
		var p := 1.0 - _throw / THROW_TIME
		var ua := hold
		var fa := hold_fa
		var up := Vector3(3.25, 0.0, 0.3)
		var out := Vector3(1.35, 0.0, 0.1)
		if p < 0.45:
			var k := smoothstep(0.0, 0.45, p)
			ua = hold.lerp(up, k)
			fa = lerpf(hold_fa, 1.6, k)
		elif p < 0.68:
			var k := smoothstep(0.45, 0.68, p)
			ua = up.lerp(out, k)
			fa = lerpf(1.6, 0.15, k)
		else:
			var k := smoothstep(0.68, 1.0, p)
			ua = out.lerp(hold, k)
			fa = lerpf(0.15, hold_fa, k)
		_rot[UARM_R] = ua
		_rot[FARM_R] = Vector3(fa, 0.0, 0.0)
		_rot[CHEST].y += -0.3 * sin(p * PI)
		_bottle.visible = p < 0.55
		_weapon.visible = p >= 0.55
	elif is_instance_valid(_bottle) and _bottle.visible:
		_bottle.visible = false
	var aim_k := clampf(_aim / 0.15, 0.0, 1.0) * clampf((AIM_TIME - _aim) / 0.08 + 0.4, 0.0, 1.0)
	if is_instance_valid(_gun):
		var aiming := _aim > 0.0
		_gun.transform = _gun_aim if aiming else _gun_back
		if _throw <= 0.0:
			_weapon.visible = not aiming
	if aim_k > 0.0:
		var r := _recoil / 0.16
		_rot[CHEST] += Vector3(-0.04 + 0.14 * r, -0.2, 0.0) * aim_k
		_rot[UARM_R] = _rot[UARM_R].lerp(Vector3(1.0 - 0.25 * r, 0.0, 0.55), aim_k)
		_rot[FARM_R] = _rot[FARM_R].lerp(Vector3(1.0, 0.0, 0.0), aim_k)
		_rot[HAND_R] = _rot[HAND_R].lerp(Vector3.ZERO, aim_k)
		_rot[UARM_L] = _rot[UARM_L].lerp(Vector3(1.3, 0.0, 0.7), aim_k)
		_rot[FARM_L] = _rot[FARM_L].lerp(Vector3(0.4, 0.0, 0.0), aim_k)
		_rot[HEAD] += Vector3(0.06, 0.16, 0.0) * aim_k

func _death_pose(delta: float, hips_pos: Vector3) -> void:
	_death_t += delta
	var p := clampf(_death_t / 0.8, 0.0, 1.0)
	var fall := p * p
	rotation.x = 1.5 * fall
	rotation.z = _death_side * fall
	position.y = _base_y + 0.1 * fall
	var buckle := sin(p * PI)
	_rot[THIGH_L] = Vector3(0.5 * buckle + 0.25 * p, 0.0, -0.15 * p)
	_rot[THIGH_R] = Vector3(0.3 * buckle + 0.1 * p, 0.0, 0.2 * p)
	_rot[SHIN_L] = Vector3(-1.1 * buckle - 0.35 * p, 0.0, 0.0)
	_rot[SHIN_R] = Vector3(-0.8 * buckle - 0.2 * p, 0.0, 0.0)
	_rot[UARM_L] = Vector3(0.4 * p, 0.0, -0.3 - 1.0 * p)
	_rot[UARM_R] = Vector3(0.6 * p, 0.0, 0.3 + 0.9 * p)
	_rot[FARM_L] = Vector3(0.4 * p, 0.0, 0.0)
	_rot[FARM_R] = Vector3(0.7 * p, 0.0, 0.0)
	_rot[SPINE] = Vector3(0.15 * p, 0.0, 0.0)
	_rot[HEAD] = Vector3(0.35 * p, 0.5 * p * signf(_death_side + 0.01), 0.0)
	hips_pos.y -= 0.08 * buckle
	_apply(hips_pos)

func _apply(hips_pos: Vector3) -> void:
	skeleton.set_bone_pose_position(HIPS, Vector3(BONES[HIPS][2]) + hips_pos)
	for i in _rot.size():
		skeleton.set_bone_pose_rotation(i, Quaternion.from_euler(_rot[i]))

# ------------------------------------------------------------------ gövde mesh'i

func _build_mesh(L: Dictionary) -> ArrayMesh:
	var k := KIT.new()
	var bulk := float(L["bulk"])
	_torso(k, L, bulk)
	_neck_and_head(k, L)
	_limbs(k, L, bulk)
	_feet_and_hands(k, L, bulk)
	_gear(k, L, bulk)
	var mesh := k.commit()
	mesh.custom_aabb = AABB(Vector3(-1.1, -0.3, -1.1), Vector3(2.2, 2.5, 2.2))
	return mesh

func _w(a: int, wa: float, b: int = -1, wb: float = 0.0) -> Array:
	return [[a, wa]] if b < 0 else [[a, wa], [b, wb]]

func _torso(k, L: Dictionary, bulk: float) -> void:
	var top: Color = L["top"]
	var inner: Color = L["inner"]
	var pants: Color = L["pants"]
	var belt: Color = L["belt"]
	var open := bool(L["open"])
	var hoodie := bool(L["hoodie"])
	var top_dark := Color(top.r * 0.62, top.g * 0.62, top.b * 0.62, top.a)
	var wx := 1.0 + 0.24 * bulk
	var wz := 1.0 + 0.32 * bulk
	var profile := [
		[0.845, 0.05, 0.045, 0.0, _w(HIPS, 1.0)],
		[0.870, 0.122, 0.096, 0.0, _w(HIPS, 1.0)],
		[0.920, 0.160, 0.114, 0.008, _w(HIPS, 1.0)],
		[0.980, 0.166, 0.116, 0.004, _w(HIPS, 1.0)],
		[1.040, 0.160, 0.112, 0.0, _w(HIPS, 0.6, SPINE, 0.4)],
		[1.100, 0.155, 0.110, -0.004, _w(SPINE, 0.8, HIPS, 0.2)],
		[1.170, 0.160, 0.114, -0.009, _w(SPINE, 0.6, CHEST, 0.4)],
		[1.250, 0.172, 0.121, -0.013, _w(CHEST, 0.85, SPINE, 0.15)],
		[1.330, 0.186, 0.126, -0.015, _w(CHEST, 1.0)],
		[1.400, 0.200, 0.122, -0.007, _w(CHEST, 1.0)],
		[1.445, 0.200, 0.112, 0.004, _w(CHEST, 1.0)],
		[1.482, 0.170, 0.096, 0.012, _w(CHEST, 0.9, NECK, 0.1)],
		[1.512, 0.118, 0.078, 0.012, _w(CHEST, 0.65, NECK, 0.35)],
		[1.538, 0.072, 0.062, 0.008, _w(NECK, 0.7, CHEST, 0.3)],
	]
	var rings := []
	for e in profile:
		var y: float = e[0]
		var belly := 1.0 + bulk * 0.25 * smoothstep(0.95, 1.15, y) * (1.0 - smoothstep(1.2, 1.4, y))
		rings.append({"c": Vector3(0.0, y, float(e[3]) - bulk * 0.02 * belly), "rx": float(e[1]) * wx, "rz": float(e[2]) * wz * belly, "w": e[4]})
	var paint := func(p: Vector3, d: Vector3, _i: int) -> Color:
		if p.y < 0.935:
			return pants
		if p.y < 0.965:
			return belt
		if open and p.y > 0.97 and p.y < 1.47:
			if d.z < -0.86:
				return inner
			if d.z < -0.8:
				return top_dark
		if hoodie:
			if p.y < 0.99:
				return top_dark
			if d.z < -0.55 and p.y > 1.0 and p.y < 1.13 and absf(p.x) < 0.11:
				return Color(top.r * 0.8, top.g * 0.8, top.b * 0.8, top.a)
		if not open and not hoodie and d.z < -0.95 and p.y > 0.97 and p.y < 1.45:
			return top_dark
		return top
	k.tube(rings, {"seg": 18, "pow": 2.25, "paint": paint})
	# Pantolon kemerinin tokası.
	k.rbox(Vector3(0.0, 0.95, -0.125 - bulk * 0.04), Vector3(0.06, 0.04, 0.012), {"w": _w(HIPS, 1.0), "col": KIT.metal(_c("#8c8274"), 0.35), "seg": 6})
	# Yaka.
	var collar := top_dark if not hoodie else top
	k.tube([
		{"c": Vector3(0.0, 1.495, 0.012), "rx": 0.098 * wx, "rz": 0.082 * wz, "w": _w(CHEST, 0.8, NECK, 0.2)},
		{"c": Vector3(0.0, 1.545, 0.018), "rx": 0.082, "rz": 0.072, "w": _w(NECK, 0.7, CHEST, 0.3)},
		{"c": Vector3(0.0, 1.575, 0.024), "rx": 0.074, "rz": 0.066, "w": _w(NECK, 1.0)},
	], {"seg": 14, "col": collar, "double": true})

func _neck_and_head(k, L: Dictionary) -> void:
	var skin_c: Color = L["skin"]
	var skin := KIT.cloth(skin_c, 0.62)
	var hair: Color = L["hair"]
	var beard := int(L["beard"])
	var hair_style := int(L["hair_style"])
	var mask := int(L["mask"])
	var skull := mask == 1
	var balaclava := Color(0.05, 0.05, 0.055, 0.45)
	k.tube([
		{"c": Vector3(0.0, 1.49, 0.012), "rx": 0.058, "rz": 0.058, "w": _w(CHEST, 0.5, NECK, 0.5)},
		{"c": Vector3(0.0, 1.57, 0.006), "rx": 0.055, "rz": 0.056, "w": _w(NECK, 1.0)},
		{"c": Vector3(0.0, 1.66, -0.004), "rx": 0.053, "rz": 0.055, "w": _w(HEAD, 0.8, NECK, 0.2)},
	], {"seg": 12, "col": balaclava if skull else skin})
	var head_profile := [
		[1.585, 0.030, 0.026, -0.058],
		[1.598, 0.052, 0.048, -0.044],
		[1.622, 0.066, 0.074, -0.022],
		[1.652, 0.074, 0.089, -0.012],
		[1.688, 0.079, 0.098, -0.008],
		[1.722, 0.081, 0.100, -0.004],
		[1.758, 0.080, 0.098, 0.0],
		[1.788, 0.073, 0.091, 0.004],
		[1.813, 0.055, 0.069, 0.006],
		[1.830, 0.026, 0.033, 0.006],
		[1.836, 0.0, 0.0, 0.006],
	]
	var rings := []
	for e in head_profile:
		rings.append({"c": Vector3(0.0, float(e[0]), float(e[3])), "rx": float(e[1]), "rz": float(e[2]), "w": _w(HEAD, 1.0)})
	var lips := KIT.cloth(Color(skin_c.r * 0.78, skin_c.g * 0.55, skin_c.b * 0.5), 0.5)
	var socket := KIT.cloth(Color(skin_c.r * 0.62, skin_c.g * 0.55, skin_c.b * 0.52), 0.6)
	var stubble := KIT.cloth(Color(skin_c.r * 0.36 + 0.06, skin_c.g * 0.36 + 0.06, skin_c.b * 0.38 + 0.06), 0.8)
	var white := KIT.cloth(_c("#d9d5c9"), 0.6)
	var paint := func(p: Vector3, d: Vector3, _i: int) -> Color:
		var y := p.y
		if skull:
			if d.z < -0.45:
				if absf(y - 1.722) < 0.018 and absf(absf(p.x) - 0.032) < 0.02:
					return balaclava
				if y > 1.69 or (y > 1.6 and y < 1.655 and fmod(absf(p.x) + 0.004, 0.018) > 0.006):
					return white
			return balaclava
		if hair_style > 0 and (y > 1.79 or (d.z > 0.15 and y > 1.64) or (absf(d.x) > 0.8 and y > 1.735 and d.z > -0.2)):
			return hair
		if d.z < -0.6 and absf(y - 1.646) < 0.006 and absf(p.x) < 0.024:
			return lips
		if d.z < -0.3 and absf(y - 1.722) < 0.013 and absf(p.x) > 0.012 and absf(p.x) < 0.055:
			return socket
		if beard > 0 and y < 1.675 and d.z < 0.1 and (y < 1.636 or absf(p.x) > 0.035 or absf(y - 1.656) < 0.008):
			return hair if beard == 2 else stubble
		return skin
	k.tube(rings, {"seg": 16, "pow": 2.1, "paint": paint})
	if mask >= 0 and mask != 3:
		return
	# Yüz: burun, gözler, kaşlar, kulaklar.
	k.ellipsoid(Vector3(0.0, 1.69, -0.097), Vector3(0.013, 0.028, 0.02), {"w": _w(HEAD, 1.0), "col": skin, "seg": 8, "rings": 5, "basis": Basis(Vector3.RIGHT, 0.25)})
	for sx: float in [-1.0, 1.0]:
		k.ellipsoid(Vector3(0.032 * sx, 1.722, -0.088), Vector3(0.012, 0.0075, 0.006), {"w": _w(HEAD, 1.0), "col": KIT.cloth(_c("#120f0e"), 0.15), "seg": 8, "rings": 4})
		k.rbox(Vector3(0.033 * sx, 1.742, -0.094), Vector3(0.03, 0.007, 0.01), {"w": _w(HEAD, 1.0), "col": hair, "seg": 6, "basis": Basis(Vector3.BACK, -0.12 * sx)})
		k.ellipsoid(Vector3(0.081 * sx, 1.712, 0.006), Vector3(0.011, 0.027, 0.019), {"w": _w(HEAD, 1.0), "col": skin, "seg": 8, "rings": 5})
	if hair_style > 0:
		k.ellipsoid(Vector3(0.0, 1.735, 0.008), Vector3(0.086, 0.104, 0.106), {"w": _w(HEAD, 1.0), "col": hair, "seg": 14, "rings": 5, "lat0": 0.05, "lat1": PI * 0.5, "basis": Basis(Vector3.RIGHT, -0.38)})

func _limb_rings(j0: int, j1: int, j2: int, parent: int, profile: Array, scale: float) -> Array:
	var a := _gp[j0]
	var b := _gp[j1]
	var c := _gp[j2]
	var rings := []
	for e in profile:
		var t: float = e[0]
		var p: Vector3
		var w: Array
		if t <= 0.0:
			p = a + (a - b) * (-t)
			w = _w(j0, 0.5, parent, 0.5)
		elif t <= 1.0:
			p = a.lerp(b, t)
			var blend := smoothstep(0.82, 1.12, t)
			w = _w(j0, 1.0 - blend, j1, blend) if blend > 0.0 else _w(j0, 1.0)
		else:
			p = b.lerp(c, t - 1.0)
			var blend2 := smoothstep(0.88, 1.12, t)
			var end_blend := smoothstep(1.85, 2.05, t)
			if end_blend > 0.0:
				w = _w(j1, 1.0 - end_blend * 0.45, j2, end_blend * 0.45)
			elif blend2 < 1.0:
				w = _w(j0, 1.0 - blend2, j1, blend2)
			else:
				w = _w(j1, 1.0)
		rings.append({"c": p + Vector3(0.0, 0.0, float(e[3])), "rx": float(e[1]) * scale, "rz": float(e[2]) * scale, "w": w})
	return rings

func _limbs(k, L: Dictionary, bulk: float) -> void:
	var top: Color = L["top"]
	var pants: Color = L["pants"]
	var cuff := Color(top.r * 0.7, top.g * 0.7, top.b * 0.7, top.a)
	var arm := [
		[-0.12, 0.052, 0.052, 0.0], [0.0, 0.066, 0.066, 0.0], [0.3, 0.062, 0.062, 0.0], [0.75, 0.054, 0.055, 0.0],
		[1.0, 0.052, 0.053, 0.004], [1.2, 0.055, 0.054, 0.0], [1.55, 0.05, 0.048, 0.0], [1.86, 0.043, 0.041, 0.0], [1.96, 0.047, 0.045, 0.0], [2.0, 0.045, 0.043, 0.0],
	]
	var leg := [
		[-0.14, 0.07, 0.075, 0.0], [0.0, 0.095, 0.1, 0.006], [0.25, 0.088, 0.093, 0.004], [0.55, 0.076, 0.08, 0.0],
		[0.85, 0.068, 0.07, -0.002], [1.0, 0.066, 0.069, -0.006], [1.15, 0.064, 0.068, 0.0], [1.35, 0.065, 0.071, 0.01],
		[1.65, 0.061, 0.064, 0.004], [1.9, 0.06, 0.062, 0.0],
	]
	var arm_scale := 1.0 + 0.3 * bulk
	var leg_scale := 1.0 + 0.2 * bulk
	var armband := bool(L["armband"])
	var band := KIT.cloth(_c("#d96a1c"), 0.5)
	for side in [[UARM_L, FARM_L, HAND_L], [UARM_R, FARM_R, HAND_R]]:
		var rings := _limb_rings(side[0], side[1], side[2], CHEST, arm, arm_scale)
		var paint := func(p: Vector3, _d: Vector3, i: int) -> Color:
			if i >= 8:
				return cuff
			if armband and side[0] == UARM_L and p.y > 1.28 and p.y < 1.33:
				return band
			return top
		k.tube(rings, {"seg": 12, "paint": paint})
		# Omuz (deltoid) yuvarlağı.
		var sx := signf(_gp[side[0]].x)
		k.ellipsoid(_gp[side[0]] + Vector3(0.012 * sx, -0.012, 0.0), Vector3(0.058, 0.064, 0.062) * arm_scale, {"w": _w(side[0], 0.7, CHEST, 0.3), "col": top, "seg": 12, "rings": 6})
	var knee := Color(minf(1.0, pants.r * 1.18), minf(1.0, pants.g * 1.18), minf(1.0, pants.b * 1.18), pants.a)
	for side in [[THIGH_L, SHIN_L, FOOT_L], [THIGH_R, SHIN_R, FOOT_R]]:
		var rings := _limb_rings(side[0], side[1], side[2], HIPS, leg, leg_scale)
		var paint := func(p: Vector3, d: Vector3, _i: int) -> Color:
			if d.z < -0.3 and absf(p.y - 0.49) < 0.05:
				return knee
			return pants
		k.tube(rings, {"seg": 12, "paint": paint})
		if bool(L["vest"]) or archetype == "vanguard":
			var sx := signf(_gp[side[0]].x)
			var thigh := _gp[side[0]].lerp(_gp[side[1]], 0.45)
			k.rbox(thigh + Vector3(0.085 * sx * leg_scale, 0.0, -0.01), Vector3(0.035, 0.12, 0.1), {"w": _w(side[0], 1.0), "col": Color(pants.r * 0.85, pants.g * 0.85, pants.b * 0.85, pants.a), "seg": 8})

func _feet_and_hands(k, L: Dictionary, bulk: float) -> void:
	var boots: Color = L["boots"]
	var sole := KIT.cloth(_c("#0d0d0d"), 0.8)
	var gloves: Color = L["gloves"]
	var skin := KIT.cloth(L["skin"], 0.62)
	var hand_col := gloves if gloves.a > 0.0 else skin
	var boot_profile := [
		[0.07, 0.036, 0.036, 0.05], [0.052, 0.048, 0.056, 0.058], [0.0, 0.053, 0.066, 0.064], [-0.06, 0.055, 0.056, 0.055],
		[-0.13, 0.053, 0.043, 0.044], [-0.185, 0.046, 0.033, 0.034], [-0.212, 0.03, 0.022, 0.03],
	]
	for side: int in [FOOT_L, FOOT_R]:
		var ankle := _gp[side]
		var rings := []
		for e in boot_profile:
			rings.append({"c": Vector3(ankle.x, float(e[3]), float(e[0])), "rx": float(e[1]) * (1.0 + bulk * 0.12), "rz": float(e[2]), "a": Vector3.RIGHT, "b": Vector3.UP})
		var paint := func(_p: Vector3, d: Vector3, _i: int) -> Color:
			return sole if d.y < -0.55 else boots
		k.tube(rings, {"seg": 12, "pow": 3.0, "paint": paint, "w": _w(side, 1.0), "cap0": true, "cap1": true})
		var shin_bone := SHIN_L if side == FOOT_L else SHIN_R
		k.tube([
			{"c": Vector3(ankle.x, 0.06, 0.004), "rx": 0.06, "rz": 0.062, "w": _w(side, 1.0)},
			{"c": Vector3(ankle.x, 0.12, 0.004), "rx": 0.058, "rz": 0.06, "w": _w(side, 0.6, shin_bone, 0.4)},
			{"c": Vector3(ankle.x, 0.19, 0.008), "rx": 0.062, "rz": 0.064, "w": _w(shin_bone, 1.0)},
		], {"seg": 12, "col": boots, "cap1": true})
	for side: int in [HAND_L, HAND_R]:
		var wrist := _gp[side]
		var sx := signf(wrist.x)
		var size := Vector3(0.05, 0.1, 0.088) * (1.0 + bulk * 0.2)
		k.rbox(wrist + Vector3(0.004 * sx, -0.07, -0.01), size, {"w": _w(side, 1.0), "col": hand_col, "seg": 10, "bevel": 0.6})
		k.ellipsoid(wrist + Vector3(-0.012 * sx, -0.045, -0.052), Vector3(0.014, 0.03, 0.015), {"w": _w(side, 1.0), "col": hand_col, "seg": 8, "rings": 4, "basis": Basis(Vector3.RIGHT, 0.5)})

func _gear(k, L: Dictionary, bulk: float) -> void:
	var wx := 1.0 + 0.24 * bulk
	var wz := 1.0 + 0.32 * bulk
	if bool(L["vest"]):
		var vest: Color = L["vest_col"]
		var vest_rings := []
		for e in [[1.08, 0.168, 0.124, -0.006, _w(SPINE, 0.7, CHEST, 0.3)], [1.18, 0.172, 0.128, -0.011, _w(SPINE, 0.5, CHEST, 0.5)], [1.30, 0.19, 0.136, -0.016, _w(CHEST, 1.0)], [1.40, 0.2, 0.13, -0.008, _w(CHEST, 1.0)], [1.45, 0.175, 0.115, 0.004, _w(CHEST, 1.0)]]:
			vest_rings.append({"c": Vector3(0.0, float(e[0]), float(e[3])), "rx": float(e[1]) * 1.06 * wx, "rz": float(e[2]) * 1.1 * wz, "w": e[4]})
		k.tube(vest_rings, {"seg": 16, "pow": 3.2, "col": vest, "double": true})
		var pouch := Color(vest.r * 1.25, vest.g * 1.25, vest.b * 1.2, vest.a)
		for i in 3:
			k.rbox(Vector3(-0.09 + 0.09 * i, 1.2, -0.152 * wz), Vector3(0.075, 0.1, 0.04), {"w": _w(CHEST, 0.6, SPINE, 0.4), "col": pouch, "seg": 8})
		for sx: float in [-1.0, 1.0]:
			k.rod(Vector3(0.1 * sx, 1.45, -0.11), Vector3(0.11 * sx, 1.5, 0.08), 0.018, 0.018, {"w": _w(CHEST, 1.0), "col": vest, "seg": 6})
	if bool(L["pack"]):
		var pack := KIT.cloth(_c("#2b2e24"), 0.85)
		var pack_dark := KIT.cloth(_c("#1d1f18"), 0.85)
		k.rbox(Vector3(0.0, 1.24, 0.205), Vector3(0.32, 0.42, 0.17), {"w": _w(CHEST, 0.85, SPINE, 0.15), "col": pack, "seg": 12, "bevel": 0.5})
		k.rbox(Vector3(0.0, 1.44, 0.21), Vector3(0.3, 0.07, 0.18), {"w": _w(CHEST, 1.0), "col": pack_dark, "seg": 10, "bevel": 0.6})
		k.rbox(Vector3(0.0, 1.13, 0.3), Vector3(0.22, 0.16, 0.05), {"w": _w(CHEST, 0.7, SPINE, 0.3), "col": pack_dark, "seg": 10, "bevel": 0.6})
		k.rod(Vector3(-0.16, 1.47, 0.2), Vector3(0.16, 1.47, 0.2), 0.05, 0.05, {"w": _w(CHEST, 1.0), "col": KIT.cloth(_c("#3d3528"), 0.9), "seg": 10})
		for sx: float in [-1.0, 1.0]:
			k.rbox(Vector3(0.175 * sx, 1.22, 0.205), Vector3(0.04, 0.2, 0.12), {"w": _w(CHEST, 1.0), "col": pack_dark, "seg": 8})
			var strap := PackedVector3Array([Vector3(0.095 * sx, 1.4, 0.13), Vector3(0.11 * sx, 1.49, 0.06), Vector3(0.11 * sx, 1.49, -0.05), Vector3(0.105 * sx, 1.4, -0.13), Vector3(0.11 * sx, 1.2, -0.135)])
			k.wire(strap, 0.014, {"w": _w(CHEST, 1.0), "col": pack_dark, "seg": 6})
	var hood := bool(L["hood"])
	if hood:
		var hood_col: Color = L["hood_col"]
		var basis := Basis(Vector3.RIGHT, Vector3.BACK, Vector3.DOWN)
		k.ellipsoid(Vector3(0.0, 1.725, 0.015), Vector3(0.112, 0.138, 0.145), {"w": _w(HEAD, 0.75, NECK, 0.25), "col": hood_col, "seg": 16, "rings": 8, "lat0": -0.62, "lat1": PI * 0.5, "basis": basis, "double": true, "inner_dark": 0.25})
	var cap := int(L["cap"])
	if cap > 0 and not hood:
		var cap_col: Color = L["cap_col"]
		match cap:
			1:
				k.ellipsoid(Vector3(0.0, 1.745, 0.004), Vector3(0.088, 0.09, 0.108), {"w": _w(HEAD, 1.0), "col": cap_col, "seg": 14, "rings": 5, "lat0": 0.0, "lat1": PI * 0.5})
				k.rbox(Vector3(0.0, 1.748, -0.13), Vector3(0.13, 0.012, 0.08), {"w": _w(HEAD, 1.0), "col": cap_col, "seg": 8, "basis": Basis(Vector3.RIGHT, 0.12)})
			2:
				k.ellipsoid(Vector3(0.0, 1.742, 0.006), Vector3(0.09, 0.105, 0.108), {"w": _w(HEAD, 1.0), "col": cap_col, "seg": 14, "rings": 6, "lat0": -0.05, "lat1": PI * 0.5, "basis": Basis(Vector3.RIGHT, -0.2)})
			3:
				k.ellipsoid(Vector3(0.0, 1.742, 0.004), Vector3(0.1, 0.108, 0.118), {"w": _w(HEAD, 1.0), "col": KIT.cloth(Color(cap_col.r, cap_col.g, cap_col.b), 0.55), "seg": 16, "rings": 6, "lat0": -0.12, "lat1": PI * 0.5})
				k.rod(Vector3(-0.09, 1.71, 0.02), Vector3(-0.07, 1.62, -0.03), 0.006, 0.006, {"w": _w(HEAD, 1.0), "col": KIT.cloth(_c("#111111"), 0.6), "seg": 5})
				k.rod(Vector3(0.09, 1.71, 0.02), Vector3(0.07, 1.62, -0.03), 0.006, 0.006, {"w": _w(HEAD, 1.0), "col": KIT.cloth(_c("#111111"), 0.6), "seg": 5})
	_mask(k, int(L["mask"]))

## Yüze oturan kabuk maske; mz: maske yüzeyinin derinliği.
func _mask_point(x: float, y: float, lift: float = 0.004) -> Vector3:
	var cx := 0.0
	var cy := 1.71
	var cz := -0.072
	var nx := x / 0.086
	var ny := (y - cy) / 0.115
	var inside := maxf(0.0, 1.0 - nx * nx - ny * ny)
	return Vector3(cx + x, y, cz - 0.05 * sqrt(inside) - lift)

func _mask(k, style: int) -> void:
	if style < 0:
		return
	var face := Basis(Vector3.RIGHT, Vector3.FORWARD, Vector3.UP)
	var w := _w(HEAD, 1.0)
	var dark := KIT.cloth(_c("#060606"), 0.4)
	match style:
		0:
			# Beyaz gülen maske.
			k.ellipsoid(Vector3(0.0, 1.71, -0.072), Vector3(0.086, 0.05, 0.115), {"w": w, "col": KIT.cloth(_c("#e4dfd2"), 0.32), "seg": 16, "rings": 6, "lat0": 0.0, "lat1": PI * 0.5, "basis": face, "double": true})
			for sx: float in [-1.0, 1.0]:
				k.ellipsoid(_mask_point(0.031 * sx, 1.728), Vector3(0.016, 0.009, 0.004), {"w": w, "col": dark, "seg": 8, "rings": 3, "basis": Basis(Vector3.BACK, 0.25 * sx)})
			var smile := PackedVector3Array()
			for i in 9:
				var t := float(i) / 8.0 * 2.0 - 1.0
				smile.append(_mask_point(t * 0.045, 1.655 - 0.016 * (1.0 - t * t) + 0.012 * absf(t)))
			k.wire(smile, 0.0035, {"w": w, "col": dark, "seg": 4})
		1:
			pass
		2:
			# Gaz maskesi.
			k.ellipsoid(Vector3(0.0, 1.7, -0.07), Vector3(0.088, 0.052, 0.12), {"w": w, "col": KIT.cloth(_c("#1a1b1a"), 0.55), "seg": 16, "rings": 6, "lat0": 0.0, "lat1": PI * 0.5, "basis": face, "double": true})
			for sx: float in [-1.0, 1.0]:
				var p := _mask_point(0.033 * sx, 1.726, 0.0)
				k.rod(p, p + Vector3(0.006 * sx, 0.0, -0.016), 0.021, 0.02, {"w": w, "col": KIT.metal(_c("#3a3a36"), 0.4), "seg": 10})
				k.rod(p + Vector3(0.006 * sx, 0.0, -0.017), p + Vector3(0.006 * sx, 0.0, -0.019), 0.016, 0.016, {"w": w, "col": KIT.metal(_c("#4a1e18"), 0.05), "seg": 10})
			var m := _mask_point(0.0, 1.645, 0.0)
			k.rod(m, m + Vector3(0.0, -0.035, -0.045), 0.03, 0.034, {"w": w, "col": KIT.metal(_c("#2c2d2a"), 0.5), "seg": 10})
			k.tube([{"c": Vector3(0.0, 1.73, 0.0), "rx": 0.088, "rz": 0.107}, {"c": Vector3(0.0, 1.745, 0.0), "rx": 0.088, "rz": 0.107}], {"w": w, "col": KIT.cloth(_c("#111111"), 0.7), "seg": 14})
		3:
			# Kırmızı bandana.
			k.ellipsoid(Vector3(0.0, 1.636, -0.03), Vector3(0.09, 0.08, 0.062), {"w": w, "col": KIT.cloth(_c("#7a1515"), 0.85), "seg": 16, "rings": 6, "lat0": -0.6, "lat1": PI * 0.5, "basis": face, "double": true})
		4:
			# Çatlak porselen bebek maskesi.
			var pale := KIT.cloth(_c("#e9ddd2"), 0.28)
			k.ellipsoid(Vector3(0.0, 1.71, -0.072), Vector3(0.086, 0.05, 0.115), {"w": w, "col": pale, "seg": 16, "rings": 6, "lat0": 0.0, "lat1": PI * 0.5, "basis": face, "double": true})
			for sx: float in [-1.0, 1.0]:
				k.ellipsoid(_mask_point(0.031 * sx, 1.725), Vector3(0.014, 0.012, 0.004), {"w": w, "col": dark, "seg": 8, "rings": 3})
				k.ellipsoid(_mask_point(0.047 * sx, 1.676), Vector3(0.014, 0.01, 0.003), {"w": w, "col": KIT.cloth(_c("#c77d7d"), 0.5), "seg": 8, "rings": 3})
			k.ellipsoid(_mask_point(0.0, 1.648), Vector3(0.012, 0.006, 0.003), {"w": w, "col": KIT.cloth(_c("#7d0f15"), 0.4), "seg": 8, "rings": 3})
			var crack := PackedVector3Array([_mask_point(0.02, 1.81), _mask_point(0.012, 1.78), _mask_point(0.024, 1.755), _mask_point(0.015, 1.735)])
			k.wire(crack, 0.0018, {"w": w, "col": dark, "seg": 4})
		5:
			# Işıklı çapraz gözlü kara maske.
			k.ellipsoid(Vector3(0.0, 1.71, -0.072), Vector3(0.086, 0.05, 0.115), {"w": w, "col": KIT.cloth(_c("#0b0b0c"), 0.35), "seg": 16, "rings": 6, "lat0": 0.0, "lat1": PI * 0.5, "basis": face, "double": true})
			var lit := KIT.glow(_c("#ff2a2a"))
			for sx: float in [-1.0, 1.0]:
				var e := 0.033 * sx
				k.rod(_mask_point(e - 0.012, 1.736, 0.003), _mask_point(e + 0.012, 1.716, 0.003), 0.0028, 0.0028, {"w": w, "col": lit, "seg": 4})
				k.rod(_mask_point(e - 0.012, 1.716, 0.003), _mask_point(e + 0.012, 1.736, 0.003), 0.0028, 0.0028, {"w": w, "col": lit, "seg": 4})
			var grin := PackedVector3Array()
			for i in 7:
				var t := float(i) / 6.0 * 2.0 - 1.0
				grin.append(_mask_point(t * 0.04, 1.652 - 0.01 * (1.0 - t * t), 0.003))
			k.wire(grin, 0.0026, {"w": w, "col": lit, "seg": 4})

# ------------------------------------------------------------------ silahlar ve eşyalar

func _build_prop(kind: String) -> ArrayMesh:
	var k := KIT.new()
	k.skinned = false
	var wood := KIT.cloth(_c("#6b4a2f"), 0.7)
	var wood_dark := KIT.cloth(_c("#3e2a1a"), 0.75)
	var steel := KIT.metal(_c("#8a8d90"), 0.32)
	var rust := KIT.metal(_c("#6a3b22"), 0.75)
	var grip := KIT.cloth(_c("#121212"), 0.8)
	match kind:
		"barbed_bat":
			k.tube([
				{"c": Vector3(0, 0, 0.105), "rx": 0.0, "rz": 0.0}, {"c": Vector3(0, 0, 0.1), "rx": 0.024, "rz": 0.024},
				{"c": Vector3(0, 0, 0.085), "rx": 0.026, "rz": 0.026}, {"c": Vector3(0, 0, 0.07), "rx": 0.016, "rz": 0.016},
				{"c": Vector3(0, 0, -0.1), "rx": 0.017, "rz": 0.017}, {"c": Vector3(0, 0, -0.3), "rx": 0.025, "rz": 0.025},
				{"c": Vector3(0, 0, -0.55), "rx": 0.034, "rz": 0.034}, {"c": Vector3(0, 0, -0.7), "rx": 0.035, "rz": 0.035},
				{"c": Vector3(0, 0, -0.722), "rx": 0.026, "rz": 0.026}, {"c": Vector3(0, 0, -0.728), "rx": 0.0, "rz": 0.0},
			], {"seg": 12, "a": Vector3.RIGHT, "b": Vector3.UP, "paint": func(p: Vector3, _d: Vector3, _i: int) -> Color: return grip if p.z > -0.12 else wood})
			var helix := PackedVector3Array()
			for i in 72:
				var t := float(i) / 71.0
				var z := lerpf(-0.24, -0.69, t)
				var r := lerpf(0.024, 0.037, clampf((-z - 0.24) / 0.3, 0.0, 1.0)) + 0.004
				var ang := t * TAU * 4.5
				helix.append(Vector3(cos(ang) * r, sin(ang) * r, z))
				if i % 6 == 3:
					var out := Vector3(cos(ang), sin(ang), 0.0)
					var base := Vector3(cos(ang) * r, sin(ang) * r, z)
					k.rod(base, base + out * 0.024 + Vector3(0, 0, 0.006), 0.0028, 0.0004, {"col": steel, "seg": 4})
					k.rod(base, base + out.rotated(Vector3.BACK, 1.2) * 0.02, 0.0025, 0.0004, {"col": steel, "seg": 4})
			k.wire(helix, 0.0022, {"col": steel, "seg": 5})
		"nail_bat":
			k.tube([
				{"c": Vector3(0, 0, 0.1), "rx": 0.0, "rz": 0.0}, {"c": Vector3(0, 0, 0.09), "rx": 0.024, "rz": 0.024},
				{"c": Vector3(0, 0, 0.07), "rx": 0.016, "rz": 0.016}, {"c": Vector3(0, 0, -0.3), "rx": 0.026, "rz": 0.026},
				{"c": Vector3(0, 0, -0.66), "rx": 0.036, "rz": 0.036}, {"c": Vector3(0, 0, -0.69), "rx": 0.0, "rz": 0.0},
			], {"seg": 12, "a": Vector3.RIGHT, "b": Vector3.UP, "col": wood_dark})
			for i in 12:
				var ang := float(i) * 2.4
				var z := -0.42 - float(i % 6) * 0.042
				var out := Vector3(cos(ang), sin(ang), 0.0)
				k.rod(out * 0.03 + Vector3(0, 0, z), out * 0.075 + Vector3(0, 0, z), 0.003, 0.001, {"col": steel, "seg": 4})
		"pipe":
			k.rod(Vector3(0, 0, 0.12), Vector3(0, 0, -0.62), 0.019, 0.019, {"col": rust, "seg": 10})
			k.rod(Vector3(0, 0, -0.62), Vector3(0, 0, -0.68), 0.027, 0.027, {"col": rust, "seg": 10})
			k.rod(Vector3(0, 0, 0.1), Vector3(0, 0, -0.08), 0.022, 0.022, {"col": grip, "seg": 10})
		"crowbar":
			var bar := PackedVector3Array([Vector3(0, 0, 0.12), Vector3(0, 0, -0.5), Vector3(0, 0.02, -0.58), Vector3(0, 0.07, -0.62), Vector3(0, 0.1, -0.6)])
			k.wire(bar, 0.013, {"col": KIT.metal(_c("#6e1515"), 0.45), "seg": 8})
		"machete":
			k.rod(Vector3(0, 0, 0.1), Vector3(0, 0, -0.04), 0.017, 0.018, {"col": grip, "seg": 8})
			k.rbox(Vector3(0, 0.012, -0.29), Vector3(0.005, 0.5, 0.052), {"col": KIT.metal(_c("#7d8084"), 0.28), "seg": 8, "bevel": 0.2, "basis": Basis(Vector3.RIGHT, PI * 0.5)})
		"axe":
			k.rod(Vector3(0, 0, 0.12), Vector3(0, 0, -0.62), 0.017, 0.02, {"col": wood, "seg": 10})
			k.rbox(Vector3(0, 0.07, -0.58), Vector3(0.022, 0.16, 0.09), {"col": KIT.metal(_c("#8a1d1d"), 0.4), "seg": 8})
			k.rbox(Vector3(0, 0.15, -0.58), Vector3(0.008, 0.02, 0.12), {"col": steel, "seg": 6})
		"shotgun":
			var black := KIT.metal(_c("#1d1e20"), 0.45)
			k.rbox(Vector3(0, -0.02, 0.12), Vector3(0.04, 0.08, 0.26), {"col": wood_dark, "seg": 8, "basis": Basis(Vector3.RIGHT, -0.12)})
			k.rbox(Vector3(0, 0.0, -0.08), Vector3(0.045, 0.07, 0.2), {"col": black, "seg": 8})
			k.rod(Vector3(0, 0.018, -0.15), Vector3(0, 0.018, -0.66), 0.012, 0.012, {"col": black, "seg": 8})
			k.rod(Vector3(0, -0.012, -0.15), Vector3(0, -0.012, -0.6), 0.01, 0.01, {"col": black, "seg": 8})
			k.rbox(Vector3(0, -0.012, -0.36), Vector3(0.036, 0.036, 0.15), {"col": wood_dark, "seg": 8})
		"molotov":
			k.tube([
				{"c": Vector3(0, -0.02, 0.0), "rx": 0.0, "rz": 0.0}, {"c": Vector3(0, -0.018, 0.0), "rx": 0.03, "rz": 0.03},
				{"c": Vector3(0, 0.1, 0.0), "rx": 0.032, "rz": 0.032}, {"c": Vector3(0, 0.14, 0.0), "rx": 0.014, "rz": 0.014},
				{"c": Vector3(0, 0.19, 0.0), "rx": 0.012, "rz": 0.012},
			], {"col": KIT.metal(_c("#3d5a2a"), 0.08), "seg": 10, "cap1": true})
			k.rod(Vector3(0, 0.18, 0.0), Vector3(0.01, 0.25, 0.0), 0.01, 0.006, {"col": KIT.cloth(_c("#cfc6b4"), 0.9), "seg": 6})
			k.ellipsoid(Vector3(0.012, 0.27, 0.0), Vector3(0.016, 0.03, 0.016), {"col": KIT.glow(_c("#ff8a2a")), "seg": 6, "rings": 4})
		"torch":
			k.rod(Vector3(0, 0, 0.05), Vector3(0, 0, -0.14), 0.016, 0.017, {"col": KIT.metal(_c("#202224"), 0.4), "seg": 10})
			k.rod(Vector3(0, 0, -0.12), Vector3(0, 0, -0.165), 0.024, 0.026, {"col": KIT.metal(_c("#2a2c2e"), 0.35), "seg": 10})
	return k.commit()
