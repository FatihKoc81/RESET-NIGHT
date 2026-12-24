extends Node3D
## Gerçek insan görünümlü 3D karakter: Quaternius CC0 "Ultimate Modular" glTF modelleri
## (iskelet + 24 animasyon). Yürüme/koşma/ateş/vuruş/ölüm animasyonlarını, eldeki silahı ve
## SALDIRI tarafının Arınma maskesini yönetir. player.gd ve enemy.gd yalnız bu API'yi kullanır.

const MODELS := {
	"survivor": "res://assets/characters/survivor.glb",
	"swat": "res://assets/characters/swat.glb",
	"raider_punk": "res://assets/characters/raider_punk.glb",
	"raider_worker": "res://assets/characters/raider_worker.glb",
	"raider_casual": "res://assets/characters/raider_casual.glb",
	"raider_punk_f": "res://assets/characters/raider_punk_f.glb",
	"defender_f": "res://assets/characters/defender_f.glb",
	"boss_suit": "res://assets/characters/boss_suit.glb"
}
const SHOTGUN_MODEL := "res://assets/weapons/q-guns50-shotgun-sawedoff.glb"
const SHOTGUN_SCALE := 0.15
const SHOTGUN_OFFSET := Vector3(0.0, -0.015, -0.03)
const LOOPS := ["Idle", "Idle_Gun", "Idle_Neutral", "Idle_Sword", "Walk", "Run", "Run_Back", "Run_Left", "Run_Right", "Run_Shoot"]
const MASK_COUNT := 7
const RAIDER_MODELS := ["raider_punk", "raider_worker", "raider_casual", "raider_punk_f"]
const DEFENDER_MODELS := ["defender_f", "swat", "raider_worker", "survivor"]

@export var model := "survivor"
## -1: rastgele maske, 0..6: belirli maske (5 ve 6 filmdeki gibi LED ışıklı), -2: maskesiz.
@export var mask_style := -2
## none / bat / shotgun / pistol / bottle
@export var weapon := "none"

var anim: AnimationPlayer
var skeleton: Skeleton3D
var body: Node3D
var weapon_node: Node3D
var dead := false
var _oneshot := 0.0
var _current := ""
var _armed_idle := "Idle"
var _built := false

## Modeller bir kez yüklenip saklanır; oyun ortasında diskten yükleme takılma yapar.
static var _scene_cache := {}

static func scene(path: String) -> PackedScene:
	if not _scene_cache.has(path):
		_scene_cache[path] = load(path)
	return _scene_cache[path] as PackedScene

## Bir modelin tüm parçaları (baş, gövde, bacak, ayak; 10-13 malzeme) tek derili yüzeyde
## birleşir: düşman başına 10-13 çizim çağrısı yerine 1. Renkler köşe rengine taşınır.
static var _merged_cache := {}
## Maske ve sopa gibi küçük parçalar da tek ağ olarak saklanır.
static var _part_cache := {}
static var _materials := {}

static func shared_material(kind: String) -> StandardMaterial3D:
	if _materials.has(kind):
		return _materials[kind]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	match kind:
		"skin":
			# Hafif kenar ışığı gece sokakta insan siluetini belirginleştirir.
			m.roughness = 0.72
			m.rim_enabled = true
			m.rim = 0.6
			m.rim_tint = 0.35
		"part":
			m.roughness = 0.55
			m.rim_enabled = true
			m.rim = 0.4
			m.rim_tint = 0.4
		"glow":
			# LED ışıklı maske şeritleri: ışıktan bağımsız, karanlıkta kendi renginde parlar.
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_materials[kind] = m
	return m

var outfit := "plain"
## Çevik kuvvet kalkanı: gövdenin önünde durur, sopa darbesinde ve ölünce iner.
var shield := false
var _shield_node: Node3D
var _guard_down := 0.0

static func merged_mesh(path: String, parts: Array, uniform := "plain") -> ArrayMesh:
	path += ":" + uniform
	if _merged_cache.has(path):
		return _merged_cache[path]
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var result: ArrayMesh = null
	var ok := not parts.is_empty()
	for node in parts:
		var mi := node as MeshInstance3D
		var mesh := mi.mesh
		if mesh == null or mesh.get_blend_shape_count() > 0 or mi.skin != (parts[0] as MeshInstance3D).skin:
			ok = false
			break
		for s in range(mesh.get_surface_count()):
			var arrays := mesh.surface_get_arrays(s)
			var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var b = arrays[Mesh.ARRAY_BONES]
			var w = arrays[Mesh.ARRAY_WEIGHTS]
			var n = arrays[Mesh.ARRAY_NORMAL]
			if b == null or w == null or n == null or b.size() != v.size() * 4 or w.size() != v.size() * 4:
				ok = false
				break
			var mat := mi.get_active_material(s) as BaseMaterial3D
			var color := mat.albedo_color if mat != null else Color(0.7, 0.7, 0.7)
			# Kıyafetlerin çizgi film gibi parlak renkleri biraz soldurulur; ten rengi korunur.
			if mat == null or not mat.resource_name.to_lower().begins_with("skin"):
				var grey := color.get_luminance()
				color = color.lerp(Color(grey, grey, grey), 0.32).darkened(0.1)
				if uniform != "plain" and grey > 0.035:
					var dye := Color("#74934f") if uniform == "forest" else Color("#3e699a")
					color = color.lerp(dye.darkened(clampf(0.55 - grey, 0.0, 0.5)), 0.76)
			var base := verts.size()
			verts.append_array(v)
			normals.append_array(n)
			bones.append_array(b)
			weights.append_array(w)
			var tint := PackedColorArray()
			tint.resize(v.size())
			tint.fill(color)
			colors.append_array(tint)
			var idx = arrays[Mesh.ARRAY_INDEX]
			if idx == null:
				for i in range(v.size()):
					indices.append(base + i)
			else:
				for i in idx:
					indices.append(base + i)
		if not ok:
			break
	if ok:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_COLOR] = colors
		arrays[Mesh.ARRAY_BONES] = bones
		arrays[Mesh.ARRAY_WEIGHTS] = weights
		arrays[Mesh.ARRAY_INDEX] = indices
		result = ArrayMesh.new()
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		result.surface_set_material(0, shared_material("skin"))
	_merged_cache[path] = result
	return result

## parts: [mesh, renk, dönüşüm, parlak mı] listesi. Parlak parçalar ikinci yüzeye gider.
static func baked_parts(key: String, parts: Array) -> ArrayMesh:
	if _part_cache.has(key):
		return _part_cache[key]
	var tools := [SurfaceTool.new(), SurfaceTool.new()]
	var used := [false, false]
	for tool in tools:
		(tool as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
	for part in parts:
		var arrays := (part[0] as Mesh).surface_get_arrays(0)
		var color: Color = part[1]
		var xf: Transform3D = part[2]
		var slot := 1 if bool(part[3]) else 0
		var tool := tools[slot] as SurfaceTool
		used[slot] = true
		var v: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
		var normal_basis := xf.basis.inverse().transposed()
		var idx = arrays[Mesh.ARRAY_INDEX]
		var order: PackedInt32Array = idx if idx != null else PackedInt32Array(range(v.size()))
		for i in order:
			tool.set_color(color)
			tool.set_normal((normal_basis * n[i]).normalized())
			tool.add_vertex(xf * v[i])
	var out := ArrayMesh.new()
	if used[0]:
		(tools[0] as SurfaceTool).commit(out)
		out.surface_set_material(out.get_surface_count() - 1, shared_material("part"))
	if used[1]:
		(tools[1] as SurfaceTool).commit(out)
		out.surface_set_material(out.get_surface_count() - 1, shared_material("glow"))
	_part_cache[key] = out
	return out

static func preload_all() -> void:
	for path in MODELS.values():
		scene(path)
	scene(SHOTGUN_MODEL)

func _ready() -> void:
	build()

func build() -> void:
	if _built:
		return
	_built = true
	if model == "random_raider":
		model = RAIDER_MODELS[randi() % RAIDER_MODELS.size()]
	elif model == "random_defender":
		model = DEFENDER_MODELS[randi() % DEFENDER_MODELS.size()]
	var packed := scene(MODELS.get(model, MODELS["survivor"]))
	body = packed.instantiate() as Node3D
	body.name = "Body"
	# Modeller +Z'ye bakar; Godot'da ileri -Z.
	body.rotation.y = PI
	add_child(body)
	anim = body.find_child("AnimationPlayer", true, false) as AnimationPlayer
	skeleton = body.find_child("Skeleton3D", true, false) as Skeleton3D
	if anim != null:
		for loop_name in LOOPS:
			if anim.has_animation(loop_name):
				anim.get_animation(loop_name).loop_mode = Animation.LOOP_LINEAR
	var builtin_pistol := body.find_child("Pistol", true, false) as Node3D
	if builtin_pistol != null:
		builtin_pistol.visible = weapon == "pistol"
		if weapon == "pistol":
			weapon_node = builtin_pistol
	if weapon == "pistol" and weapon_node == null:
		_borrow_pistol()
	elif weapon == "bat" or weapon == "shotgun" or weapon == "bottle":
		_attach_hand_weapon(weapon)
	if shield:
		_attach_shield()
	if mask_style != -2:
		_attach_mask(mask_style if mask_style >= 0 else randi() % MASK_COUNT)
	_armed_idle = "Idle_Gun" if weapon == "pistol" or weapon == "shotgun" else ("Idle_Sword" if weapon == "bat" else "Idle")
	_merge_body()
	for mesh in body.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).visibility_range_end = 75.0
	_play(_armed_idle, 0.0)

func _merge_body() -> void:
	if skeleton == null:
		return
	var parts := []
	for node in skeleton.get_children():
		if node is MeshInstance3D and node.name != "Pistol" and node.visible:
			parts.append(node)
	var merged := merged_mesh(MODELS.get(model, MODELS["survivor"]), parts, outfit)
	if merged == null:
		return
	var single := MeshInstance3D.new()
	single.name = "BodyMesh"
	single.mesh = merged
	single.skin = (parts[0] as MeshInstance3D).skin
	skeleton.add_child(single)
	single.skeleton = NodePath("..")
	single.cast_shadow = (parts[0] as MeshInstance3D).cast_shadow
	for node in parts:
		skeleton.remove_child(node)
		node.queue_free()

func _process(delta: float) -> void:
	if _oneshot > 0.0:
		_oneshot -= delta
	if _shield_node != null:
		_guard_down = maxf(0.0, _guard_down - delta)
		var low := dead or _guard_down > 0.0
		var ease_in := 1.0 - exp(-10.0 * delta)
		_shield_node.position = _shield_node.position.lerp(Vector3(-0.42, 0.42, -0.34) if low else Vector3(-0.1, 0.98, -0.5), ease_in)
		_shield_node.rotation.x = lerpf(_shield_node.rotation.x, -1.25 if low else 0.08, ease_in)

func drop_guard(seconds: float) -> void:
	_guard_down = maxf(_guard_down, seconds)

func _attach_shield() -> void:
	_shield_node = Node3D.new()
	_shield_node.name = "RiotShield"
	add_child(_shield_node)
	_shield_node.position = Vector3(-0.1, 0.98, -0.5)
	var steel := Color("#23282d")
	var rim := Color("#4b5258")
	var pieces := [
		[_box(Vector3(0.4, 1.12, 0.03)), steel, _xf(Vector3.ZERO, Vector3.ZERO), false],
		[_box(Vector3(0.17, 1.12, 0.03)), steel, _xf(Vector3(-0.27, 0, 0.04), Vector3(0, 28, 0)), false],
		[_box(Vector3(0.17, 1.12, 0.03)), steel, _xf(Vector3(0.27, 0, 0.04), Vector3(0, -28, 0)), false],
		[_box(Vector3(0.36, 0.13, 0.035)), Color("#9fb6c4"), _xf(Vector3(0, 0.36, -0.002), Vector3.ZERO), false],
		[_box(Vector3(0.42, 0.03, 0.045)), rim, _xf(Vector3(0, 0.56, 0), Vector3.ZERO), false],
		[_box(Vector3(0.42, 0.03, 0.045)), rim, _xf(Vector3(0, -0.56, 0), Vector3.ZERO), false],
		[_box(Vector3(0.56, 0.055, 0.036)), Color("#b3221c"), _xf(Vector3(0, -0.12, -0.004), Vector3(0, 0, 47)), false],
		[_box(Vector3(0.56, 0.055, 0.036)), Color("#b3221c"), _xf(Vector3(0, -0.12, -0.004), Vector3(0, 0, -47)), false],
	]
	_baked_node(_shield_node, "Shield", baked_parts("riot_shield", pieces)).visibility_range_end = 75.0

## Hareket hızına göre bekle/yürü/koş. Tek seferlik animasyon sürerken beklenir.
func locomotion(speed: float, shooting := false) -> void:
	if dead or _oneshot > 0.0:
		return
	var target := _armed_idle
	if speed > 4.4:
		target = "Run_Shoot" if shooting else "Run"
	elif speed > 0.6:
		target = "Run_Shoot" if shooting else "Walk"
	var scale_speed := 1.0
	if target == "Walk":
		scale_speed = clampf(speed / 1.9, 0.7, 1.6)
	elif target == "Run" or target == "Run_Shoot":
		scale_speed = clampf(speed / 5.5, 0.75, 1.35)
	_play(target, 0.18, scale_speed)

func trigger_swing() -> void:
	_oneshot_play("Sword_Slash" if weapon == "bat" else "Punch_Right", 1.5)

func trigger_shoot() -> void:
	_oneshot_play("Idle_Gun_Shoot" if weapon == "pistol" else "Gun_Shoot", 1.6)

func trigger_hit() -> void:
	if _oneshot > 0.0:
		return
	_oneshot_play("HitRecieve" if randf() < 0.5 else "HitRecieve_2", 1.7)

func trigger_interact() -> void:
	_oneshot_play("Interact", 1.2)

func trigger_wave() -> void:
	_oneshot_play("Wave", 1.0)

## Kept for older callers (eski kapsül karakter API'si).
func trigger_bite() -> void:
	trigger_swing()

func die() -> void:
	if dead:
		return
	dead = true
	_oneshot = 0.0
	if anim != null and anim.has_animation("Death"):
		anim.play("Death", 0.12)
		_current = "Death"

func revive() -> void:
	dead = false
	_oneshot = 0.0
	_current = ""
	_play(_armed_idle, 0.0)

func current_animation() -> String:
	return _current

func _oneshot_play(anim_name: String, speed: float) -> void:
	if dead or anim == null or not anim.has_animation(anim_name):
		return
	# Yürüme hızına göre ölçeklenmiş speed_scale vuruş/ateş animasyonunu da hızlandırmasın.
	anim.speed_scale = 1.0
	anim.play(anim_name, 0.08, speed)
	anim.seek(0.0, true)
	_current = anim_name
	_oneshot = anim.get_animation(anim_name).length / speed * 0.92

func _play(anim_name: String, blend: float, speed := 1.0) -> void:
	if anim == null or not anim.has_animation(anim_name):
		return
	if _current == anim_name and anim.is_playing():
		anim.speed_scale = speed
		return
	anim.play(anim_name, blend)
	anim.speed_scale = speed
	_current = anim_name

# ------------------------------------------------------------------ ekipman

func _bone_attachment(bone: String) -> BoneAttachment3D:
	if skeleton == null or skeleton.find_bone(bone) < 0:
		return null
	var attach := BoneAttachment3D.new()
	attach.bone_name = bone
	skeleton.add_child(attach)
	return attach

## İskelet uzayında istenen dönüşümü kemiğin dinlenme pozuna göre yerel dönüşüme çevirir.
func _local_to_bone(bone: String, desired: Transform3D) -> Transform3D:
	var rest := skeleton.get_bone_global_rest(skeleton.find_bone(bone))
	return rest.affine_inverse() * desired

func _borrow_pistol() -> void:
	# Swat modelindeki deri bağlı tabancayı bu iskelete taşı (aynı kemik adları).
	var donor := scene(MODELS["swat"]).instantiate()
	var pistol := donor.find_child("Pistol", true, false) as MeshInstance3D
	if pistol != null and skeleton != null:
		pistol.get_parent().remove_child(pistol)
		pistol.owner = null
		skeleton.add_child(pistol)
		pistol.skeleton = NodePath("..")
		pistol.visible = true
		weapon_node = pistol
	donor.free()

func _attach_hand_weapon(kind: String) -> void:
	var attach := _bone_attachment("Wrist.R")
	if attach == null:
		return
	var holder := Node3D.new()
	holder.name = "HandWeapon"
	attach.add_child(holder)
	# Kemiğin yerel ekseni: +Y parmaklara doğru. Silah avuçta, namlu/uç parmak yönüne.
	holder.transform = Transform3D(Basis(), Vector3(0.0, 0.09, 0.02))
	weapon_node = holder
	if kind == "bat":
		var pieces := [
			[_cyl(0.026, 0.045, 0.86), Color("#5a4332"), _xf(Vector3(0, 0.36, 0), Vector3.ZERO), false],
			[_cyl(0.03, 0.03, 0.16), Color("#141414"), _xf(Vector3(0, -0.02, 0), Vector3.ZERO), false],
		]
		for i in range(10):
			var angle := float(i) * 1.37
			pieces.append([_box(Vector3(0.012, 0.012, 0.11)), Color("#9a958d"), _xf(Vector3(cos(angle) * 0.04, 0.5 + float(i) * 0.03, sin(angle) * 0.04), Vector3(0, rad_to_deg(angle), 0)), false])
		_baked_node(holder, "Bat", baked_parts("bat", pieces))
	elif kind == "bottle":
		_baked_node(holder, "Bottle", baked_parts("bottle", [
			[_cyl(0.045, 0.045, 0.17), Color("#4a6b2c"), _xf(Vector3(0, 0.06, 0), Vector3.ZERO), false],
			[_cyl(0.017, 0.04, 0.09), Color("#4a6b2c"), _xf(Vector3(0, 0.19, 0), Vector3.ZERO), false],
			[_cyl(0.02, 0.012, 0.08), Color("#ff9a2e"), _xf(Vector3(0, 0.27, 0), Vector3.ZERO), true],
		]))
	else:
		# Pompalı: Quaternius "Ultimate Guns" (CC0) modeli. Modelde namlu +X, üst +Y;
		# kemikte namlu parmak yönüne (+Y), silahın üstü elin sırtına (-Z) bakar.
		var gun := scene(SHOTGUN_MODEL).instantiate() as Node3D
		gun.name = "Shotgun"
		holder.add_child(gun)
		gun.transform = Transform3D(Basis(Vector3(0, 1, 0), Vector3(0, 0, -1), Vector3(-1, 0, 0)).scaled(Vector3.ONE * SHOTGUN_SCALE), SHOTGUN_OFFSET)
		for mesh in gun.find_children("*", "MeshInstance3D", true, false):
			(mesh as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

func _attach_mask(style: int) -> void:
	var attach := _bone_attachment("Head")
	if attach == null:
		return
	var holder := Node3D.new()
	holder.name = "PurgeMask"
	attach.add_child(holder)
	# Yüz, modelin +Z yönünde (iskelet uzayı); kafa merkezi kemiğin ~13 cm üstünde.
	var head_rest := skeleton.get_bone_global_rest(skeleton.find_bone("Head"))
	var desired := Transform3D(Basis(), head_rest.origin + Vector3(0.0, 0.13, 0.115))
	holder.transform = _local_to_bone("Head", desired)
	_baked_node(holder, "Mask", baked_parts("mask%d" % style, _mask_pieces(style)))

func _mask_pieces(style: int) -> Array:
	var colors := [Color("#e3ddcf"), Color("#cfc6b0"), Color("#c9938d"), Color("#e6e8dc"), Color("#151619"), Color("#141417"), Color("#17181b")]
	var dark := Color("#0b0b0c")
	style = clampi(style, 0, colors.size() - 1)
	var face := SphereMesh.new()
	face.radius = 0.5
	face.height = 1.0
	face.radial_segments = 18
	face.rings = 9
	var face_xf := Transform3D(Basis().scaled(Vector3(0.225, 0.27, 0.11)), Vector3.ZERO)
	var pieces := [[face, colors[style], face_xf, false]]
	if style < 5:
		var eye := Color("#ff3b2f") if style == 4 else dark
		pieces.append([_box(Vector3(0.055, 0.03, 0.02)), eye, _xf(Vector3(-0.05, 0.03, 0.05), Vector3(0, 0, -8)), style == 4])
		pieces.append([_box(Vector3(0.055, 0.03, 0.02)), eye, _xf(Vector3(0.05, 0.03, 0.05), Vector3(0, 0, 8)), style == 4])
	match style:
		0:
			pieces.append([_box(Vector3(0.11, 0.014, 0.02)), dark, _xf(Vector3(0, -0.06, 0.05), Vector3.ZERO), false])
			pieces.append([_box(Vector3(0.014, 0.03, 0.02)), dark, _xf(Vector3(-0.058, -0.048, 0.048), Vector3(0, 0, 25)), false])
			pieces.append([_box(Vector3(0.014, 0.03, 0.02)), dark, _xf(Vector3(0.058, -0.048, 0.048), Vector3(0, 0, -25)), false])
		1:
			for i in range(5):
				pieces.append([_box(Vector3(0.016, 0.03, 0.02)), dark, _xf(Vector3(-0.044 + float(i) * 0.022, -0.065, 0.048), Vector3.ZERO), false])
			pieces.append([_box(Vector3(0.03, 0.025, 0.02)), dark, _xf(Vector3(0, -0.015, 0.055), Vector3.ZERO), false])
		2:
			pieces.append([_cyl(0.04, 0.045, 0.05), Color("#d49a9a"), _xf(Vector3(0, -0.025, 0.07), Vector3(90, 0, 0)), false])
			pieces.append([_box(Vector3(0.012, 0.016, 0.01)), dark, _xf(Vector3(-0.014, -0.025, 0.097), Vector3.ZERO), false])
			pieces.append([_box(Vector3(0.012, 0.016, 0.01)), dark, _xf(Vector3(0.014, -0.025, 0.097), Vector3.ZERO), false])
		3:
			pieces.append([_box(Vector3(0.1, 0.022, 0.02)), Color("#a01820"), _xf(Vector3(0, -0.06, 0.05), Vector3.ZERO), false])
			var nose := SphereMesh.new()
			nose.radius = 0.022
			nose.height = 0.044
			nose.radial_segments = 10
			nose.rings = 5
			pieces.append([nose, Color("#c4141c"), _xf(Vector3(0, -0.01, 0.07), Vector3.ZERO), false])
		5:
			# Pembe LED: çarpı gözler ve dikişli gülümseme.
			var pink := Color("#ff2f8f")
			for side in [-1.0, 1.0]:
				pieces.append([_box(Vector3(0.06, 0.009, 0.012)), pink, _xf(Vector3(side * 0.05, 0.03, 0.056), Vector3(0, 0, 40)), true])
				pieces.append([_box(Vector3(0.06, 0.009, 0.012)), pink, _xf(Vector3(side * 0.05, 0.03, 0.056), Vector3(0, 0, -40)), true])
			for i in range(7):
				var t := (float(i) - 3.0) / 3.0
				pieces.append([_box(Vector3(0.022, 0.008, 0.012)), pink, _xf(Vector3(t * 0.07, -0.062 + t * t * 0.022, 0.05 - absf(t) * 0.008), Vector3(0, 0, t * 24.0)), true])
		6:
			# Mavi LED: dar göz çizgileri, alından çeneye şerit ve geniş sırıtış.
			var cyan := Color("#28e6ff")
			pieces.append([_box(Vector3(0.06, 0.01, 0.012)), cyan, _xf(Vector3(-0.05, 0.03, 0.056), Vector3(0, 0, -12)), true])
			pieces.append([_box(Vector3(0.06, 0.01, 0.012)), cyan, _xf(Vector3(0.05, 0.03, 0.056), Vector3(0, 0, 12)), true])
			pieces.append([_box(Vector3(0.008, 0.09, 0.012)), cyan, _xf(Vector3(0, 0.1, 0.098), Vector3(-25, 0, 0)), true])
			for i in range(9):
				var t := (float(i) - 4.0) / 4.0
				pieces.append([_box(Vector3(0.02, 0.009, 0.012)), cyan, _xf(Vector3(t * 0.085, -0.055 + t * t * 0.03, 0.05 - absf(t) * 0.01), Vector3(0, 0, t * 30.0)), true])
	return pieces

func _xf(pos: Vector3, rot_deg: Vector3) -> Transform3D:
	return Transform3D(Basis.from_euler(rot_deg * (PI / 180.0)), pos)

func _baked_node(parent: Node3D, node_name: String, mesh: Mesh) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.name = node_name
	node.mesh = mesh
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visibility_range_end = 40.0
	parent.add_child(node)
	return node

func _box(size: Vector3) -> BoxMesh:
	var mesh := BoxMesh.new()
	mesh.size = size
	return mesh

func _cyl(top: float, bottom: float, height: float) -> CylinderMesh:
	var mesh := CylinderMesh.new()
	mesh.top_radius = top
	mesh.bottom_radius = bottom
	mesh.height = height
	mesh.radial_segments = 12
	return mesh
