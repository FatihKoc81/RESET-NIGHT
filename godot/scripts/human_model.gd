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
const RAIDER_MODELS := ["raider_punk", "raider_worker", "raider_casual", "raider_punk_f"]
const DEFENDER_MODELS := ["defender_f", "swat", "raider_worker", "survivor"]

@export var model := "survivor"
## -1: rastgele maske, 0..4: belirli maske, -2: maskesiz.
@export var mask_style := -2
## none / bat / shotgun / pistol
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
	elif weapon == "bat" or weapon == "shotgun":
		_attach_hand_weapon(weapon)
	if mask_style != -2:
		_attach_mask(mask_style if mask_style >= 0 else randi() % 5)
	_armed_idle = "Idle_Gun" if weapon == "pistol" or weapon == "shotgun" else ("Idle_Sword" if weapon == "bat" else "Idle")
	for mesh in body.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).visibility_range_end = 75.0
	_play(_armed_idle, 0.0)

func _process(delta: float) -> void:
	if _oneshot > 0.0:
		_oneshot -= delta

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
		_part(holder, _cyl(0.026, 0.045, 0.86), _mat(Color("#5a4332"), 0.85), Vector3(0, 0.36, 0), Vector3.ZERO)
		_part(holder, _cyl(0.03, 0.03, 0.16), _mat(Color("#141414"), 0.9), Vector3(0, -0.02, 0), Vector3.ZERO)
		var nail := _mat(Color("#9a958d"), 0.4, 0.7)
		for i in range(10):
			var angle := float(i) * 1.37
			_part(holder, _box(Vector3(0.012, 0.012, 0.11)), nail, Vector3(cos(angle) * 0.04, 0.5 + float(i) * 0.03, sin(angle) * 0.04), Vector3(0, rad_to_deg(angle), 0))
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
	var colors := [Color("#e3ddcf"), Color("#cfc6b0"), Color("#c9938d"), Color("#e6e8dc"), Color("#151619")]
	var dark := _mat(Color("#0b0b0c"), 0.9)
	var mask_mat := _mat(colors[style], 0.45)
	var face := SphereMesh.new()
	face.radius = 0.5
	face.height = 1.0
	face.is_hemisphere = false
	var face_node := _part(holder, face, mask_mat, Vector3.ZERO, Vector3.ZERO)
	face_node.scale = Vector3(0.225, 0.27, 0.11)
	var eye_mat: Material = dark
	if style == 4:
		eye_mat = _glow(Color("#ff3b2f"))
	_part(holder, _box(Vector3(0.055, 0.03, 0.02)), eye_mat, Vector3(-0.05, 0.03, 0.05), Vector3(0, 0, -8))
	_part(holder, _box(Vector3(0.055, 0.03, 0.02)), eye_mat, Vector3(0.05, 0.03, 0.05), Vector3(0, 0, 8))
	match style:
		0:
			_part(holder, _box(Vector3(0.11, 0.014, 0.02)), dark, Vector3(0, -0.06, 0.05), Vector3.ZERO)
			_part(holder, _box(Vector3(0.014, 0.03, 0.02)), dark, Vector3(-0.058, -0.048, 0.048), Vector3(0, 0, 25))
			_part(holder, _box(Vector3(0.014, 0.03, 0.02)), dark, Vector3(0.058, -0.048, 0.048), Vector3(0, 0, -25))
		1:
			for i in range(5):
				_part(holder, _box(Vector3(0.016, 0.03, 0.02)), dark, Vector3(-0.044 + float(i) * 0.022, -0.065, 0.048), Vector3.ZERO)
			_part(holder, _box(Vector3(0.03, 0.025, 0.02)), dark, Vector3(0, -0.015, 0.055), Vector3.ZERO)
		2:
			var snout := _part(holder, _cyl(0.04, 0.045, 0.05), _mat(Color("#d49a9a"), 0.6), Vector3(0, -0.025, 0.07), Vector3(90, 0, 0))
			snout.name = "Snout"
			_part(holder, _box(Vector3(0.012, 0.016, 0.01)), dark, Vector3(-0.014, -0.025, 0.097), Vector3.ZERO)
			_part(holder, _box(Vector3(0.012, 0.016, 0.01)), dark, Vector3(0.014, -0.025, 0.097), Vector3.ZERO)
		3:
			_part(holder, _box(Vector3(0.1, 0.022, 0.02)), _mat(Color("#a01820"), 0.5), Vector3(0, -0.06, 0.05), Vector3.ZERO)
			var nose := SphereMesh.new()
			nose.radius = 0.022
			nose.height = 0.044
			_part(holder, nose, _mat(Color("#c4141c"), 0.4), Vector3(0, -0.01, 0.07), Vector3.ZERO)
		_:
			pass

func _part(parent: Node3D, mesh: Mesh, material: Material, pos: Vector3, rot_deg: Vector3) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.position = pos
	node.rotation_degrees = rot_deg
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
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

func _mat(color: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = rough
	material.metallic = metal
	return material

func _glow(color: Color) -> StandardMaterial3D:
	var material := _mat(color, 0.4)
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 3.0
	return material
