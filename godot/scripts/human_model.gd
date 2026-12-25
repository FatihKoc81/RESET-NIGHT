extends Node3D
## Gerçekçi insan karakteri: ortak iskelet (55 kemik), ortak hareket kitaplığı, gerçek kumaş/ten
## dokulu gövde. Yürüme/koşma/ateş/vuruş/ölüm hareketlerini, eldeki silahı ve SALDIRI tarafının
## Arınma maskesini yönetir. player.gd, enemy.gd, ally.gd ve menüler yalnız bu API'yi kullanır.
## Modellerin kaynağı ve lisansı: assets/kisiler/LICENSE.txt

const DIR := "res://assets/kisiler/"
const MODELS := {
	"survivor": DIR + "survivor.glb",
	"swat": DIR + "swat.glb",
	"raider_punk": DIR + "raider_punk.glb",
	"raider_worker": DIR + "raider_worker.glb",
	"raider_casual": DIR + "raider_casual.glb",
	"raider_punk_f": DIR + "raider_punk_f.glb",
	"raider_leather": DIR + "raider_leather.glb",
	"raider_denim": DIR + "raider_denim.glb",
	"defender_f": DIR + "defender_f.glb",
	"boss_suit": DIR + "boss_suit.glb"
}
const MOTIONS := DIR + "hareketler.glb"
## Kalça yüksekliği oranı: ortak hareketlerin kalça konumu boya göre ölçeklenir.
const HIP := {"survivor": 1.1266, "swat": 1.0581, "raider_punk_f": 1.0072}
const HIP_DEFAULT := 0.9765
const WEAPONS := {
	"shotgun": "res://assets/silahlar/shotgun.glb",
	"pistol": "res://assets/silahlar/pistol.glb",
	"bat": "res://assets/silahlar/sopa.glb",
	"bottle": "res://assets/silahlar/sise.glb"
}
const SHIELD_MODEL := "res://assets/silahlar/kalkan.glb"
const LOOPS := ["Idle", "Idle_Neutral", "Idle_Gun", "Idle_Pistol", "Idle_Sword", "Idle_Fight", "Idle_Shield",
	"Walk", "Walk_2", "Walk_3", "Trot", "Run_2", "Run", "Trot_Shield", "Walk_Gun", "Trot_Gun", "Run_Gun", "Sprint_Gun",
	"Walk_Shoot", "Trot_Shoot", "Run_Shoot", "Walk_Pistol", "Trot_Pistol", "Run_Pistol",
	"Hurt", "Kneel", "Sit", "Talk", "Listen", "Fold", "Fix"]
const DEATHS := ["Death", "Death_2", "Death_3", "Death_4"]
## Yürüyüş kümeleri: [en yüksek hız, hareket, hareketin doğal hızı (m/sn)]. Ayak kaymasın diye
## oynatma hızı = gerçek hız / doğal hız.
const GAITS := {
	"free": [[1.5, "Walk", 0.95], [3.3, "Trot", 2.83], [5.9, "Run_2", 4.72], [99.0, "Run", 7.12]],
	"gun": [[1.7, "Walk_Gun", 1.08], [3.6, "Trot_Gun", 3.37], [6.4, "Run_Gun", 4.72], [99.0, "Sprint_Gun", 7.12]],
	"gun_fire": [[1.7, "Walk_Shoot", 1.08], [3.6, "Trot_Shoot", 3.37], [99.0, "Run_Shoot", 4.72]],
	"pistol": [[1.7, "Walk_Pistol", 1.1], [3.6, "Trot_Pistol", 3.37], [99.0, "Run_Pistol", 4.72]],
	"shield": [[99.0, "Trot_Shield", 2.83]]
}
const MASK_COUNT := 7
const RAIDER_MODELS := ["raider_punk", "raider_worker", "raider_casual", "raider_punk_f", "raider_leather", "raider_denim"]
const DEFENDER_MODELS := ["defender_f", "swat", "survivor"]
## Takım kıyafetleri: kumaşın rengi hafifçe boyanır.
const OUTFIT_TINT := {"forest": Color(0.78, 1.0, 0.7), "night": Color(0.62, 0.72, 1.0), "blue": Color(0.62, 0.78, 1.15)}

@export var model := "survivor"
## -1: rastgele maske, 0..6: belirli maske (5 ve 6 ışık şeritli), -2: maskesiz.
@export var mask_style := -2
## none / bat / shotgun / pistol / bottle
@export var weapon := "none"
## Ateşli silah taşırken yakın vuruşta kısa süre sopaya geçer (oyuncu).
@export var melee_prop := false

var anim: AnimationPlayer
var skeleton: Skeleton3D
var body: Node3D
var weapon_node: Node3D
var dead := false
var outfit := "plain"
## Çevik kuvvet kalkanı: gövdenin önünde durur, sopa darbesinde ve ölünce iner.
var shield := false
var _shield_node: Node3D
var _guard_down := 0.0
var _oneshot := 0.0
var _current := ""
var _armed_idle := "Idle"
var _built := false
var _melee_node: Node3D
var _melee_time := 0.0
var _kick := 0.0
var _weapon_rest := Transform3D()
var _hips: SkeletonModifier3D
var _walk_clip := "Walk"

## Modeller bir kez yüklenip saklanır; oyun ortasında diskten yükleme takılma yapar.
static var _scene_cache := {}
static var _library: AnimationLibrary
static var _tinted := {}
static var _shadow_mesh: QuadMesh

static func scene(path: String) -> PackedScene:
	if not _scene_cache.has(path):
		_scene_cache[path] = load(path)
	return _scene_cache[path] as PackedScene

## Bütün insanların paylaştığı hareketler (tek kitaplık, tek bellek).
static func motions() -> AnimationLibrary:
	if _library != null:
		return _library
	var donor := scene(MOTIONS).instantiate()
	var player := donor.find_child("AnimationPlayer", true, false) as AnimationPlayer
	_library = AnimationLibrary.new()
	for anim_name in player.get_animation_list():
		var clip := player.get_animation(anim_name)
		clip.loop_mode = Animation.LOOP_LINEAR if String(anim_name) in LOOPS else Animation.LOOP_NONE
		_library.add_animation(anim_name, clip)
	donor.free()
	return _library

static func preload_all() -> void:
	motions()
	for path in MODELS.values():
		scene(path)
	for path in WEAPONS.values():
		scene(path)
	scene(SHIELD_MODEL)
	for i in range(MASK_COUNT):
		scene("res://assets/maskeler/maske%d.glb" % i)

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
	if not MODELS.has(model):
		model = "survivor"
	body = scene(MODELS[model]).instantiate() as Node3D
	body.name = "Body"
	# Modeller +Z'ye bakar; Godot'da ileri -Z.
	body.rotation.y = PI
	add_child(body)
	skeleton = body.find_child("Skeleton3D", true, false) as Skeleton3D
	skeleton.motion_scale = HIP.get(model, HIP_DEFAULT)
	anim = AnimationPlayer.new()
	anim.name = "AnimationPlayer"
	body.add_child(anim)
	anim.root_node = NodePath("..")
	anim.add_animation_library("", motions())
	_walk_clip = ["Walk", "Walk", "Walk_2", "Walk_3"][randi() % 4]
	if weapon != "none":
		_attach_weapon()
	if shield:
		_attach_shield()
	if mask_style != -2:
		_attach_mask(mask_style if mask_style >= 0 else randi() % MASK_COUNT)
	match weapon:
		"shotgun": _armed_idle = "Idle_Gun"
		"pistol": _armed_idle = "Idle_Pistol"
		"bat": _armed_idle = "Idle_Sword"
		_: _armed_idle = "Idle"
	if shield:
		_armed_idle = "Idle_Shield"
	_apply_outfit()
	for mesh in body.find_children("*", "MeshInstance3D", true, false):
		var mi := mesh as MeshInstance3D
		mi.visibility_range_end = 75.0
		if mi.name != "Govde":
			mi.visibility_range_end = 45.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground_shadow()
	_play(_armed_idle, 0.0)
	anim.seek(randf() * 1.5, true)

func _apply_outfit() -> void:
	if not OUTFIT_TINT.has(outfit):
		return
	var mi := skeleton.get_node_or_null("Govde") as MeshInstance3D
	if mi == null:
		return
	var key := model + ":" + outfit
	if not _tinted.has(key):
		var m := mi.mesh.surface_get_material(0).duplicate() as BaseMaterial3D
		m.albedo_color = m.albedo_color * (OUTFIT_TINT[outfit] as Color)
		_tinted[key] = m
	mi.set_surface_override_material(0, _tinted[key])

## Ayak altı temas gölgesi: gece ışığında insanın yere basmasını sağlar (tek dörtgen).
func _ground_shadow() -> void:
	if _shadow_mesh == null:
		var grad := Gradient.new()
		grad.colors = PackedColorArray([Color(0, 0, 0, 0.62), Color(0, 0, 0, 0.3), Color(0, 0, 0, 0)])
		grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		var tex := GradientTexture2D.new()
		tex.gradient = grad
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 64
		tex.height = 64
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.albedo_texture = tex
		mat.render_priority = -5
		_shadow_mesh = QuadMesh.new()
		_shadow_mesh.size = Vector2(1.15, 1.15)
		_shadow_mesh.orientation = PlaneMesh.FACE_Y
		_shadow_mesh.material = mat
	var blob := MeshInstance3D.new()
	blob.name = "GroundShadow"
	blob.mesh = _shadow_mesh
	blob.position.y = 0.025
	blob.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blob.visibility_range_end = 40.0
	add_child(blob)

func _process(delta: float) -> void:
	if _oneshot > 0.0:
		_oneshot -= delta
	if _kick > 0.0 and is_instance_valid(weapon_node):
		_kick = maxf(0.0, _kick - delta * 6.5)
		var k := _kick * _kick
		weapon_node.transform = _weapon_rest * Transform3D(Basis(Vector3.RIGHT, k * 0.16), Vector3(0.0, k * 0.012, k * 0.055))
	if _melee_time > 0.0:
		_melee_time -= delta
		if _melee_time <= 0.0 and is_instance_valid(_melee_node) and is_instance_valid(weapon_node):
			_melee_node.visible = false
			weapon_node.visible = true
	if _shield_node != null:
		_guard_down = maxf(0.0, _guard_down - delta)
		var low := dead or _guard_down > 0.0
		var ease_in := 1.0 - exp(-10.0 * delta)
		_shield_node.position = _shield_node.position.lerp(Vector3(-0.42, 0.42, -0.34) if low else Vector3(0.05, 1.02, -0.46), ease_in)
		_shield_node.rotation.x = lerpf(_shield_node.rotation.x, -1.25 if low else 0.06, ease_in)

func drop_guard(seconds: float) -> void:
	_guard_down = maxf(_guard_down, seconds)

func _attach_shield() -> void:
	_shield_node = scene(SHIELD_MODEL).instantiate() as Node3D
	_shield_node.name = "RiotShield"
	add_child(_shield_node)
	_shield_node.position = Vector3(0.05, 1.02, -0.46)
	for mesh in _shield_node.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).visibility_range_end = 75.0

func _gait_set(shooting: bool) -> String:
	if shield:
		return "shield"
	match weapon:
		"shotgun": return "gun_fire" if shooting else "gun"
		"pistol": return "pistol"
	return "free"

## Hareket hızına göre bekle/yürü/koş. Tek seferlik hareket sürerken beklenir.
func locomotion(speed: float, shooting := false) -> void:
	if dead or _oneshot > 0.0:
		return
	if speed <= 0.45:
		_turn_hips(0.0)
		_play(_armed_idle, 0.22)
		return
	var backwards := false
	var holder := get_parent() as CharacterBody3D
	if holder != null and weapon in ["shotgun", "pistol"]:
		# Silahlı kişi nişan yönüne bakar; bacaklar gidilen yöne döner, geri giderken ters oynar.
		var local := global_transform.basis.inverse() * holder.velocity
		var angle := atan2(-local.x, -local.z)
		if absf(angle) > 1.95:
			backwards = true
			angle = wrapf(angle - PI, -PI, PI)
		_turn_hips(clampf(angle, -1.25, 1.25))
	for step in GAITS[_gait_set(shooting)]:
		if speed <= float(step[0]):
			var clip := String(step[1])
			var pace := clampf(speed / float(step[2]), 0.6, 1.75)
			if clip == "Walk":
				clip = _walk_clip
				pace = clampf(speed / 0.85, 0.75, 1.7)
			_play(clip, 0.2, -pace if backwards else pace)
			return

func _turn_hips(angle: float) -> void:
	if _hips == null:
		if absf(angle) < 0.05:
			return
		_hips = preload("res://scripts/hip_turn.gd").new()
		skeleton.add_child(_hips)
	_hips.target = angle

func trigger_swing() -> void:
	if weapon == "bat":
		_oneshot_play("Sword_Slash" if randf() < 0.6 else "Sword_Slash_2", 1.5)
	elif weapon == "bottle":
		_oneshot_play("Throw", 1.35)
	elif melee_prop and weapon != "none":
		if _melee_node == null:
			_melee_node = _hand_item("bat")
		if _melee_node != null and is_instance_valid(weapon_node):
			_melee_node.visible = true
			weapon_node.visible = false
			_melee_time = 0.72
		_oneshot_play("Sword_Slash", 1.5)
	else:
		_oneshot_play("Punch_Right", 1.5)

func trigger_shoot() -> void:
	_kick = 1.0
	var holder := get_parent() as CharacterBody3D
	if holder != null and Vector2(holder.velocity.x, holder.velocity.z).length() > 0.6:
		# Koşarken ateş: bacaklar durmaz, yalnız silah teper.
		return
	_oneshot_play("Idle_Gun_Shoot" if weapon == "pistol" else "Gun_Shoot", 1.5)

func trigger_reload() -> void:
	if _oneshot > 0.0 or dead:
		return
	var holder := get_parent() as CharacterBody3D
	if holder != null and Vector2(holder.velocity.x, holder.velocity.z).length() > 0.6:
		return
	_oneshot_play("Reload_Pistol" if weapon == "pistol" else "Reload_Gun", 1.7)

func trigger_hit() -> void:
	if _oneshot > 0.0:
		return
	_oneshot_play("HitRecieve" if randf() < 0.5 else "HitRecieve_2", 1.15)

func trigger_interact() -> void:
	_oneshot_play("Interact", 1.4)

func trigger_wave() -> void:
	_oneshot_play("Wave", 1.0)

## Kept for older callers (eski kapsül karakter API'si).
func trigger_bite() -> void:
	trigger_swing()

## Bekleme pozunu değiştirir (menü ve yaralı asker sahneleri).
func pose(anim_name: String, blend := 0.0) -> void:
	_armed_idle = anim_name
	_oneshot = 0.0
	_turn_hips(0.0)
	_play(anim_name, blend)

func die() -> void:
	if dead:
		return
	dead = true
	_oneshot = 0.0
	_turn_hips(0.0)
	if anim != null:
		anim.speed_scale = 1.0
		var clip := String(DEATHS[randi() % DEATHS.size()])
		anim.play(clip, 0.12, 1.35)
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
	# Yürüme hızına göre ölçeklenmiş speed_scale vuruş/ateş hareketini de hızlandırmasın.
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

## Avuç içi yerleşim (el kemiğinin yerel ekseninde; +Y parmaklara, +Z işaret parmağı tarafına).
static func grip(kind: String) -> Transform3D:
	match kind:
		"shotgun":
			return Transform3D(Vector3(0.9878, 0.156, 0.0), Vector3(0.0392, -0.2485, 0.9678), Vector3(0.1509, -0.956, -0.2516), Vector3(-0.036, 0.088, 0.012))
		"pistol":
			return Transform3D(Vector3(0.9996, 0.03, 0.0), Vector3(0.0021, -0.0698, 0.9976), Vector3(0.0299, -0.9971, -0.0698), Vector3(-0.034, 0.088, 0.022))
	return Transform3D(Vector3(0.9988, 0.0059, 0.0492), Vector3(-0.0496, 0.119, 0.9917), Vector3(0.0, -0.9929, 0.1191), Vector3(-0.036, 0.09, 0.01 if kind == "bottle" else 0.0))

func _hand_item(kind: String) -> Node3D:
	var attach := _bone_attachment("hand_r")
	if attach == null:
		return null
	var item := scene(WEAPONS[kind]).instantiate() as Node3D
	item.name = kind.capitalize()
	attach.add_child(item)
	item.transform = grip(kind)
	for mesh in item.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		(mesh as MeshInstance3D).visibility_range_end = 45.0
	if kind == "bottle":
		var flame := OmniLight3D.new()
		flame.light_color = Color(1.0, 0.55, 0.2)
		flame.light_energy = 0.7
		flame.omni_range = 2.6
		flame.position = Vector3(0, 0.2, 0)
		flame.distance_fade_enabled = true
		flame.distance_fade_begin = 14.0
		flame.distance_fade_length = 4.0
		item.add_child(flame)
	return item

func _attach_weapon() -> void:
	if not WEAPONS.has(weapon):
		return
	weapon_node = _hand_item(weapon)
	if weapon_node != null:
		_weapon_rest = weapon_node.transform

func _attach_mask(style: int) -> void:
	var attach := _bone_attachment("head")
	if attach == null:
		return
	var mask := scene("res://assets/maskeler/maske%d.glb" % clampi(style, 0, MASK_COUNT - 1)).instantiate() as Node3D
	mask.name = "PurgeMask"
	attach.add_child(mask)
	# Maske baş ekleminin merkezine göre modellendi ve +Z'ye bakar.
	var rest := skeleton.get_bone_global_rest(skeleton.find_bone("head"))
	var fit := 0.95 if model == "raider_punk_f" else (1.06 if model in ["swat", "survivor", "defender_f"] else 1.0)
	mask.transform = rest.affine_inverse() * Transform3D(Basis().scaled(Vector3.ONE * fit), rest.origin + (Vector3(0, 0, 0.012) if model == "raider_punk_f" else Vector3.ZERO))
