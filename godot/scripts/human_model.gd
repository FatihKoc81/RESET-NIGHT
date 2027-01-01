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
const ARSENAL := preload("res://scripts/arsenal.gd")
const WEAPONS := {
	"kartal50": "res://assets/quality/kartal50.glb",
	"mt76": "res://assets/quality/mt76.glb",
	"tufek": "res://assets/silahlar/tufek.glb",
	"makineli": "res://assets/silahlar/makineli.glb",
	"kalas": "res://assets/silahlar/kalas.glb",
	"durbunlu": "res://assets/silahlar/durbunlu.glb",
	"shotgun": "res://assets/silahlar/shotgun.glb",
	"pistol": "res://assets/silahlar/pistol.glb",
	"bat": "res://assets/silahlar/sopa.glb",
	"bottle": "res://assets/silahlar/sise.glb"
}
const SHIELD_MODEL := "res://assets/silahlar/kalkan.glb"
const LOOPS := ["Idle", "Idle_Neutral", "Idle_Gun", "Idle_Pistol", "Idle_Sword", "Idle_Fight", "Idle_Shield",
	"Walk", "Walk_2", "Walk_3", "Trot", "Run_2", "Run", "Trot_Shield", "Walk_Gun", "Trot_Gun", "Run_Gun", "Sprint_Gun",
	"Walk_Shoot", "Trot_Shoot", "Run_Shoot", "Walk_Pistol", "Trot_Pistol", "Run_Pistol",
	"Crouch_Idle", "Crouch_Aim", "Crouch_Walk", "Crouch_Run",
	"Hurt", "Kneel", "Sit", "Talk", "Listen", "Fold", "Fix"]
const DEATHS := ["Death", "Death_2", "Death_3", "Death_4"]
## Yürüyüş kümeleri: [en yüksek hız, hareket, hareketin doğal hızı (m/sn)]. Ayak kaymasın diye
## oynatma hızı = gerçek hız / doğal hız.
const GAITS := {
	"free": [[1.5, "Walk", 0.95], [3.3, "Trot", 2.83], [5.9, "Run_2", 4.72], [99.0, "Run", 7.12]],
	"gun": [[1.7, "Walk_Gun", 1.08], [3.6, "Trot_Gun", 3.37], [6.4, "Run_Gun", 4.72], [99.0, "Sprint_Gun", 7.12]],
	"gun_fire": [[1.7, "Walk_Shoot", 1.08], [3.6, "Trot_Shoot", 3.37], [99.0, "Run_Shoot", 4.72]],
	"pistol": [[1.7, "Walk_Pistol", 1.1], [3.6, "Trot_Pistol", 3.37], [99.0, "Run_Pistol", 4.72]],
	"shield": [[99.0, "Trot_Shield", 2.83]],
	"crouch": [[0.95, "Crouch_Walk", 0.57], [99.0, "Crouch_Run", 2.95]]
}
const MASK_COUNT := 7
const RAIDER_MODELS := ["raider_punk", "raider_worker", "raider_casual", "raider_punk_f", "raider_leather", "raider_denim"]
const DEFENDER_MODELS := ["defender_f", "swat", "survivor"]
## Takım kıyafetleri: kumaşın rengi hafifçe boyanır.
const OUTFIT_TINT := {"forest": Color(0.78, 1.0, 0.7), "night": Color(0.62, 0.72, 1.0), "blue": Color(0.62, 0.78, 1.15)}

@export var model := "survivor"
## -1: rastgele maske, 0..6: belirli maske (5 ve 6 ışık şeritli), -2: maskesiz.
@export var mask_style := -2
## none / bat / bottle ya da ateşli silahlardan biri (arsenal.gd HOLD)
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
## Üst gövde katmanı (beden.gd): nişan, şarjör, sarsılma, sol el, bacak dönüşü.
var _beden: SkeletonModifier3D
## Nişan açısı (yukarı +). Oyuncuda kameradan gelir.
var aim_pitch := 0.0
## Silahı omzunda tutar (oyuncu nişan alırken).
var aiming := false
var crouched := false
var _aim_left := 0.0
var _layer_left := 0.0
var _layer_grip := false
var _held := {}
var _slung := {}
var _flash: Node3D
var _mag_hand: MeshInstance3D
var _mag_from := -1.0
var _mag_to := -1.0
var _look := 0.0
var _darbe_ms := -9999
var _roll_left := 0.0
var _posed := false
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
	_beden = preload("res://scripts/beden.gd").new()
	_beden.name = "Beden"
	_beden.library = motions()
	skeleton.add_child(_beden)
	if weapon != "none":
		_attach_weapon()
	if shield:
		_attach_shield()
	if mask_style != -2:
		_attach_mask(mask_style if mask_style >= 0 else randi() % MASK_COUNT)
	_armed_idle = _idle_clip()
	_apply_outfit()
	var quality := preload("res://scripts/graphics_quality.gd").quality()
	if quality > 0:
		preload("res://scripts/night_surface_detail.gd").apply_actor(body, quality == 2)
	for mesh in body.find_children("*", "MeshInstance3D", true, false):
		var mi := mesh as MeshInstance3D
		mi.visibility_range_end = 75.0
		if mi.name != "Govde":
			mi.visibility_range_end = 45.0
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ground_shadow()
	_yuz_bul()
	_play(_armed_idle, 0.0)
	anim.seek(randf() * 1.5, true)

func _idle_clip() -> String:
	if shield:
		return "Idle_Shield"
	if ARSENAL.two_handed(weapon):
		return "Idle_Gun"
	match weapon:
		"pistol", "kartal50": return "Idle_Pistol"
		"bat": return "Idle_Sword"
	return "Idle"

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
	add_to_group("golge_govde")
	if preload("res://scripts/isik_hacmi.gd").aktif != null:
		return   # yerdeki gölge zeminin gölgelendiricisinde hesaplanır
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

## Yüz ifadesi (tools/harita/kisi.py): öfke ve bağırma, göz kırpma, konuşma. Yalnız kameraya yakın kişide çalışır.
var _yuz: MeshInstance3D
var _yuz_sekil := PackedInt32Array()
var _yuz_deger := Vector3.ZERO
var _bagir := 0.0
var _konus := 0.0
var _kirp := 2.0
var _yuz_ara := 0.0
var sakin := false

func _yuz_bul() -> void:
	var mi := skeleton.get_node_or_null("Govde") as MeshInstance3D
	if mi == null or mi.get_blend_shape_count() < 3:
		return
	for ad in ["ofke", "kirp", "konus"]:
		_yuz_sekil.append(mi.find_blend_shape_by_name(ad))
	if _yuz_sekil.find(-1) == -1:
		_yuz = mi
		_kirp = randf_range(0.5, 4.0)

func bagir(sure := 0.5) -> void:
	_bagir = maxf(_bagir, sure)

func konus(sure := 1.5) -> void:
	_konus = maxf(_konus, sure)

func _yuz_isle(delta: float) -> void:
	_bagir = maxf(0.0, _bagir - delta)
	_konus = maxf(0.0, _konus - delta)
	_kirp -= delta
	_yuz_ara -= delta
	if _yuz_ara > 0.0:
		return
	_yuz_ara = 0.033
	var goz := get_viewport().get_camera_3d() if is_inside_tree() else null
	if goz == null or goz.global_position.distance_squared_to(global_position) > 200.0:
		if _yuz_deger != Vector3.ZERO:
			_yuz_deger = Vector3.ZERO
			for i in _yuz_sekil:
				_yuz.set_blend_shape_value(i, 0.0)
		return
	var hedef := Vector3(0.0 if sakin else 0.28, 0.0, 0.0)
	if dead:
		hedef = Vector3(0.10, 0.85, 0.35)
	else:
		if _bagir > 0.0:
			hedef.x = 1.0
		if _konus > 0.0:
			hedef.z = 0.25 + 0.6 * absf(sin(Time.get_ticks_msec() * 0.0125 + float(get_instance_id() % 97)))
		if _kirp < 0.13:
			hedef.y = 1.0
			if _kirp <= 0.0:
				_kirp = randf_range(1.8, 5.5)
	var yeni := Vector3(lerpf(_yuz_deger.x, hedef.x, 0.34), lerpf(_yuz_deger.y, hedef.y, 0.6 if not dead else 0.12), lerpf(_yuz_deger.z, hedef.z, 0.45))
	if yeni.distance_squared_to(_yuz_deger) < 0.000004:
		return
	_yuz_deger = yeni
	for i in range(3):
		_yuz.set_blend_shape_value(_yuz_sekil[i], yeni[i])

func _process(delta: float) -> void:
	if _yuz != null:
		_yuz_isle(delta)
	if _oneshot > 0.0:
		_oneshot -= delta
	_upper_body(delta)
	if _kick > 0.0 and is_instance_valid(weapon_node):
		_kick = maxf(0.0, _kick - delta * 7.5)
		var k := _kick * _kick
		weapon_node.transform = _weapon_rest * Transform3D(Basis(Vector3.RIGHT, k * 0.07), Vector3(0.0, k * 0.008, k * 0.05))
		_beden.recoil = k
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

## Yerdeki gölgenin boyu (isik_hacmi.gd): eğilince kısalır, düşünce yalnız temas karartısı kalır.
func golge_boyu() -> float:
	if dead:
		return 0.46
	return 1.12 if crouched else 1.7

## Omuz kamerasının burnunun dibine giren ekip arkadaşı görüntüyü kapatmasın.
var mate := false

func _clear_camera() -> void:
	var eye := get_viewport().get_camera_3d() if is_inside_tree() else null
	if eye == null or body == null:
		return
	var gap := eye.global_position.distance_to(global_position + Vector3.UP * 1.4)
	var seen := gap > (1.2 if body.visible else 1.45)
	if body.visible != seen:
		body.visible = seen

## Üst katmanı seçer: tek seferlik hareket (şarjör, sarsılma), nişan ya da hiçbiri.
func _upper_body(delta: float) -> void:
	if mate:
		_clear_camera()
	if _beden == null:
		return
	_look -= delta
	if _look <= 0.0:
		# Uzaktaki kişide gövde katmanı çalışmaz.
		_look = 0.4
		var eye := get_viewport().get_camera_3d() if is_inside_tree() else null
		_beden.active = eye == null or eye.global_position.distance_to(global_position) < 38.0
	if _roll_left > 0.0:
		_roll_left -= delta
		if _roll_left <= 0.0:
			body.rotation.y = PI
	_aim_left = maxf(0.0, _aim_left - delta)
	_layer_left = maxf(0.0, _layer_left - delta)
	var armed := ARSENAL.is_firearm(weapon) and is_instance_valid(weapon_node) and weapon_node.visible
	var two := armed and ARSENAL.two_handed(weapon)
	if _mag_to > 0.0:
		_swap_magazine()
	if dead or _posed or _oneshot > 0.0:
		_beden.weight = 0.0
		_beden.grip = 0.0
		return
	if _layer_left > 0.0:
		_beden.weight = 1.0
		_beden.grip = 1.0 if two and _layer_grip else 0.0
	elif armed and not shield and (aiming or _aim_left > 0.0):
		_layer("Gun_Shoot" if two else "Idle_Gun_Shoot", 0.0)
		_beden.time = 0.0
		_beden.weight = 1.0
		_beden.grip = 1.0 if two else 0.0
	else:
		_beden.weight = 0.0
		_beden.grip = 1.0 if two else 0.0
	_beden.pitch = aim_pitch
	_beden.bias = 0.11 if two else 0.0
	if two:
		_beden.weapon = weapon_node
		_beden.left_point = ARSENAL.HOLD[weapon].left

func _layer(clip: String, speed: float) -> void:
	if _beden.clip != clip:
		_beden.clip = clip
		_beden.time = 0.0
	_beden.speed = speed

## Tek seferlik üst gövde hareketi; bacaklar durmaz.
func _layer_play(clip: String, speed: float, keep_grip: bool, part := 1.0) -> void:
	if dead or _beden == null or not anim.has_animation(clip):
		return
	_beden.clip = clip
	_beden.time = 0.0
	_beden.speed = speed
	_layer_grip = keep_grip
	_layer_left = anim.get_animation(clip).length / speed * part

## Şarjör: sol el eskisini çeker, bir süre elinde görünür, yenisini takar.
func _swap_magazine() -> void:
	if not is_instance_valid(weapon_node):
		return
	var part := weapon_node.find_child("Sarjor", true, false) as MeshInstance3D
	var on: bool = _layer_left > 0.0 and _beden.clip == "Reload_Gun"
	var out: bool = on and _beden.time > _mag_from and _beden.time < _mag_to
	if part != null:
		part.visible = not out
		if out and _mag_hand == null:
			var palm := _bone_attachment("hand_l")
			if palm != null:
				_mag_hand = MeshInstance3D.new()
				_mag_hand.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				palm.add_child(_mag_hand)
		if _mag_hand != null:
			_mag_hand.visible = out
			if out and _mag_hand.mesh != part.mesh:
				_mag_hand.mesh = part.mesh
				var box := part.mesh.get_aabb()
				var pose := Basis(Vector3(0, 0, -1), Vector3(-0.2, 0.98, 0), Vector3(0.98, 0.2, 0)).orthonormalized()
				_mag_hand.transform = Transform3D(pose, Vector3(0.045, 0.085, 0.0) - pose * (box.position + box.size * 0.5))
	if not on:
		_mag_to = -1.0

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
	if crouched:
		return "crouch"
	if ARSENAL.two_handed(weapon):
		return "gun_fire" if shooting and not _beden.active else "gun"
	return "pistol" if weapon in ["pistol", "kartal50"] else "free"

## Hareket hızına göre bekle/yürü/koş. Tek seferlik hareket sürerken beklenir.
func locomotion(speed: float, shooting := false) -> void:
	if shooting:
		_aim_left = maxf(_aim_left, 0.5)
	if dead or _oneshot > 0.0:
		return
	if speed <= 0.45:
		_turn_hips(0.0)
		_play("Crouch_Idle" if crouched else _armed_idle, 0.22)
		return
	var backwards := false
	var holder := get_parent() as CharacterBody3D
	if holder != null and ARSENAL.is_firearm(weapon):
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
	if _beden != null:
		_beden.target = angle

func trigger_swing() -> void:
	bagir(0.45)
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

## Atış: silah teper, namlu alevi çıkar, kovan fırlar. Bacaklar ne yapıyorsa onu sürdürür.
func trigger_shoot(player := false) -> void:
	_kick = 1.0
	_aim_left = maxf(_aim_left, 1.6 if player else 0.9)
	if not is_instance_valid(weapon_node) or not ARSENAL.HOLD.has(weapon):
		return
	var points: Dictionary = ARSENAL.HOLD[weapon]
	if not is_instance_valid(_flash) or _flash.get_parent() != weapon_node:
		if is_instance_valid(_flash):
			_flash.queue_free()
		_flash = preload("res://scripts/namlu.gd").new()
		weapon_node.add_child(_flash)
		_flash.position = points.muzzle
	_flash.flash(1.25 if weapon in ["shotgun", "durbunlu"] else 1.0, player)
	if player:
		var layer: Node = preload("res://scripts/iz_katmani.gd").of(get_tree().current_scene)
		if layer != null:
			var holder := get_parent() as CharacterBody3D
			var frame := weapon_node.global_transform
			layer.set_meta("zemin", global_position.y)
			layer.shell(frame * (points.shell as Vector3), global_transform.basis.x.normalized(), holder.velocity if holder != null else Vector3.ZERO, weapon == "shotgun")

## Namlu ucu (dünya uzayında); silah yoksa göğüs hizası.
func muzzle_point() -> Vector3:
	if is_instance_valid(weapon_node) and weapon_node.is_inside_tree() and ARSENAL.HOLD.has(weapon):
		return weapon_node.global_transform * (ARSENAL.HOLD[weapon].muzzle as Vector3)
	return global_transform * Vector3(0.1, 1.35, -0.6)

## Baş merkezi: kafadan vuruş bununla ölçülür.
func head_point() -> Vector3:
	var bone := skeleton.find_bone("head") if skeleton != null else -1
	if bone < 0:
		return global_position + Vector3.UP * 1.62
	return skeleton.global_transform * (skeleton.get_bone_global_pose(bone) * Vector3(0, 0.09, 0.02))

func trigger_reload(seconds := 0.0) -> void:
	if dead or _oneshot > 0.0 or not ARSENAL.is_firearm(weapon):
		return
	var clip := "Reload_Pistol" if weapon in ["pistol", "kartal50"] else "Reload_Gun"
	var length := anim.get_animation(clip).length
	_layer_play(clip, length / seconds if seconds > 0.0 else 1.7, false)
	if clip == "Reload_Gun" and weapon != "shotgun":
		_mag_from = length * 0.24
		_mag_to = length * 0.68

## Merminin değdiği yere göre tepki: baş geriye savrulur, omuz döner, bacak bükülür.
func darbe(at: Vector3, dir: Vector3, guc := 1.0) -> int:
	if dead or _beden == null or skeleton == null:
		return 1
	var yerel := skeleton.global_transform.affine_inverse() * at
	var yon := (skeleton.global_basis.orthonormalized().inverse() * dir)
	yon.y = 0.0
	if yon.length() < 0.05:
		return 1
	var boy := at.y - global_position.y
	var yer := 0 if boy > 1.5 else (4 if boy < 0.82 else (1 if absf(yerel.x) < 0.09 else (2 if yerel.x > 0.0 else 3)))
	_beden.active = true
	_darbe_ms = Time.get_ticks_msec()
	_beden.darbe(yer, yon.normalized(), guc * (1.25 if yer == 0 else 1.0))
	return yer

func trigger_hit() -> void:
	bagir(0.3)
	if _oneshot > 0.0 or (_layer_left > 0.0 and _beden.clip in ["Reload_Gun", "Reload_Pistol"]):
		return
	if Time.get_ticks_msec() - _darbe_ms < 90 and randf() < 0.65:
		return   # yerel sarsma yeter; her mermide aynı hareket oynamasın
	_layer_play("HitRecieve" if randf() < 0.5 else "HitRecieve_2", 1.25, true, 0.7)

## Ağır darbe: sopa ya da yakın pompalı geriye sendeletir.
func stagger() -> void:
	if _oneshot <= 0.0:
		_turn_hips(0.0)
		_oneshot_play("Knockback", 1.15)

## Yuvarlanma. "angle": gidilen yönün gövdeye göre açısı.
func roll(angle: float, seconds: float) -> void:
	if dead or not anim.has_animation("Roll"):
		return
	_oneshot = 0.0
	_layer_left = 0.0
	_turn_hips(0.0)
	body.rotation.y = PI + angle
	_roll_left = seconds
	_oneshot_play("Roll", anim.get_animation("Roll").length / seconds)
	_oneshot = seconds

func throw_item() -> void:
	_layer_play("Throw_2" if anim.has_animation("Throw_2") else "Throw", 1.4, false)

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
	_posed = anim_name != _idle_clip()
	_oneshot = 0.0
	_turn_hips(0.0)
	_play(anim_name, blend)

func die() -> void:
	if dead:
		return
	dead = true
	_oneshot = 0.0
	_layer_left = 0.0
	_turn_hips(0.0)
	if _roll_left > 0.0:
		_roll_left = 0.0
		body.rotation.y = PI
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
		"shotgun", "tufek", "makineli", "kalas", "durbunlu", "mt76":
			return Transform3D(Vector3(0.9878, 0.156, 0.0), Vector3(0.0392, -0.2485, 0.9678), Vector3(0.1509, -0.956, -0.2516), Vector3(-0.036, 0.088, 0.012))
		"pistol", "kartal50":
			# Model 30 derece aşağı bakıyor; elde düz dursun.
			return Transform3D(Vector3(0.9996, 0.03, 0.0), Vector3(0.0021, -0.0698, 0.9976), Vector3(0.0299, -0.9971, -0.0698), Vector3(-0.034, 0.088, 0.022)) * Transform3D(Basis(Vector3.RIGHT, 0.524), Vector3.ZERO)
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
	if not _held.has(weapon):
		_held[weapon] = _hand_item(weapon)
	weapon_node = _held[weapon]
	if weapon_node != null:
		weapon_node.visible = true
		_weapon_rest = grip(weapon)
		weapon_node.transform = _weapon_rest

## Eldeki silahı değiştirir; öteki sırta asılır.
func set_weapon(kind: String) -> void:
	if kind == weapon and is_instance_valid(weapon_node):
		return
	for held in _held.values():
		if is_instance_valid(held):
			held.visible = false
	weapon = kind
	_attach_weapon()
	_armed_idle = _idle_clip()
	_mag_to = -1.0
	for slung in _slung:
		_slung[slung].visible = slung != kind
	_layer_play("Draw", 1.5, false)

## Kullanılmayan uzun silahları sırtta gösterir (yalnız oyuncu).
func sling(kinds: Array) -> void:
	for kind in kinds:
		if not ARSENAL.two_handed(kind) or _slung.has(kind):
			continue
		var attach := _bone_attachment("spine_03")
		if attach == null:
			return
		var item := scene(WEAPONS[kind]).instantiate() as Node3D
		attach.add_child(item)
		# Dipçik sağ omuzda, namlu sol kalçaya: sırta yapışık durur, karenin üstüne taşmaz.
		var muzzle := Vector3(0.36, -0.93, 0).normalized()
		var flat := Basis(Vector3.BACK, (-muzzle).cross(Vector3.BACK), -muzzle)
		var rest := skeleton.get_bone_global_rest(skeleton.find_bone("spine_03"))
		item.transform = rest.affine_inverse() * Transform3D(flat.scaled(Vector3.ONE * 0.9), rest.origin + Vector3(-0.07, 0.0, -0.185))
		for mesh in item.find_children("*", "MeshInstance3D", true, false):
			(mesh as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		item.visible = kind != weapon
		_slung[kind] = item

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
