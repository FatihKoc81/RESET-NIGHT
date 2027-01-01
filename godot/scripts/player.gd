extends CharacterBody3D

const BAT_DAMAGE:= 30.0
const BAT_COOLDOWN:= 0.7
const BAT_RANGE:= 2.8
const STUN_CHANCE:= 0.2
const MAG_SIZE:= 4
const RELOAD_DURATION:= 1.6
const MOLOTOV_SCENE:= preload("res://scenes/weapons/Molotov.tscn")
const FIRST_AID_HEAL:= 45.0
const VANGUARD_VISUAL:= preload("res://scenes/characters/VanguardSurvivor.tscn")
const PadLook := preload("res://scripts/gamepad_look.gd")
const HUMAN_MODEL_SCRIPT:= preload("res://scripts/human_model.gd")
const ARSENAL:= preload("res://scripts/arsenal.gd")
const ROLL_TIME:= 0.62
const ROLL_COST:= 26.0
const ROLL_SPEED:= 7.6
const HEAT_MAX:= 0.045

@export var move_speed:= 5.2
@export var max_health:= 100.0
var health:= 100.0
var stamina:= 100.0
var bat_durability:= 100.0
var shotgun_ammo:= 4
var shotgun_reserve:= 24
## 0: ana silah (otomatik), 1: ikinci silah (pompalı ya da tabanca)
var weapon_slot:= 0
var primary_id:= "tufek"
var secondary_id:= "standard"
var rifle_ammo:= 30
var rifle_reserve:= 120
var rifle_reload:= 0.0
var heat:= 0.0
var crouched:= false
var roll_left:= 0.0
var _roll_dir:= Vector3.ZERO
var _swap_left:= 0.0
var _climb:= 0.0
var _reload_steps:= 0
var _body_height:= 1.8
var molotov_count:= 3
var bat_timer:= 0.0
var shotgun_timer:= 0.0
const SHELL_TIME:= 0.44
const SCAN_RANGE:= 32.0
const SCAN_COOLDOWN:= 20.0
var focused:= false
var scan_wait:= 0.0
var squad_marker := Vector3.INF
var marker_left := 0.0
var scan_time:= 0.0
var contacts: Array[Vector3] = []
var reload_timer:= 0.0
var invulnerable:= 0.0
var hud: Node
var flashlight_on:= true
var player_side:= "defense"
var nearby_loot: Node3D
var dead:= false
var bat_damage_mult:= 1.0

var controls_locked:= false
var local_slot: int = 0
var _shake:= 0.0

var _recoil:= 0.0
var _pivot_base:= Vector3.ZERO


const CAMERA_RETURN_SPEED:= 5.0

const MOVE_ACCEL_FACTOR:= 10.0
var _camera_distance:= -1.0
var _ship_view := false
var _ship_weapon: Node3D
var _ship_weapon_id := ""
var _view_sleeve: Node3D
var _view_model_offset := Vector3(.19,-.19,-.28)
var _view_model_roll := Vector3.ZERO
var _view_quality := 0

@onready var camera: Camera3D = $CameraPivot/SpringArm3D/Camera3D
@onready var flashlight: SpotLight3D = $CameraPivot/Flashlight

func _ready() -> void:
	if LocalGamepad.active and local_slot == 0:
		local_slot = 1
	add_to_group("player")

	collision_mask = 3

	if is_instance_valid(camera) and local_slot != 2:
		camera.make_current()

	var camera_arm:= get_node_or_null("CameraPivot/SpringArm3D") as SpringArm3D
	if is_instance_valid(camera_arm):
		camera_arm.add_excluded_object(get_rid())
		camera_arm.spring_length = 2.35
		camera_arm.margin = 0.18
	var body_shape:= get_node_or_null("CollisionShape3D") as CollisionShape3D
	if body_shape != null:
		body_shape.shape = body_shape.shape.duplicate()
	_apply_saved_character()
	var session_manager:= get_node_or_null("/root/NetworkManager")
	if is_instance_valid(session_manager):
		player_side = str(session_manager.player_side)
	health = max_health
	call_deferred("_find_hud")
	flashlight_on = flashlight.is_on
	var mobile_input:= get_node_or_null("/root/MobileInputManager")
	if is_instance_valid(mobile_input):
		mobile_input.is_flashlight_on = flashlight_on

	var gun:= get_node_or_null("WeaponPivot/Gun3D")
	if gun != null:
		for mesh in gun.find_children("*", "MeshInstance3D", true, false):
			(mesh as MeshInstance3D).visible = false
	var pivot:= get_node_or_null("CameraPivot") as Node3D
	if pivot != null:
		_pivot_base = pivot.position
	var graphics := preload("res://scripts/graphics_quality.gd")
	_view_quality = graphics.quality()
	_ship_view = NetworkManager.chapter == preload("res://scripts/purge_years.gd").SHIP_CHAPTER or (graphics.first_person() and not NetworkManager.in_match and not LocalGamepad.active)
	if _ship_view:
		_pivot_base.x = 0.0
		visual_ship_view()
	_apply_profile_upgrades()
	if NetworkManager.in_match:
		max_health = 100.0
		health = 100.0
	$InventoryManager.add_item("spiked_bat", 1)
	$InventoryManager.add_item("molotov", molotov_count)
	$InventoryManager.add_item("first_aid", 1 + _upgrade("medkit"))
	molotov_count = 0
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _upgrade(id: String) -> int:
	var profile:= get_node_or_null("/root/PlayerProfile")
	if profile == null:
		return 0
	return int(profile.upgrade_level(id))

func _apply_profile_upgrades() -> void:
	max_health += 20.0 * _upgrade("armor")
	health = max_health
	shotgun_reserve += 8 * _upgrade("ammo")
	rifle_reserve += int(ARSENAL.gun(primary_id).mag) * _upgrade("ammo")
	molotov_count += _upgrade("molotov")
	bat_damage_mult = 1.0 + 0.15 * _upgrade("bat")


func _apply_saved_character() -> void:
	var config:= ConfigFile.new()
	config.load("user://settings.cfg")
	var character:= str(config.get_value("player", "character", "leader"))
	if local_slot == 2:
		character = "sentinel" if character != "sentinel" else "vanguard"

	var models:= {"vanguard": "swat", "sentinel": "defender_f", "scout": "raider_punk_f"}
	models["leader"] = "survivor"
	var old_visual:= get_node_or_null("Visual")
	if is_instance_valid(old_visual):
		remove_child(old_visual)
		old_visual.queue_free()
	var visual: Node3D
	if character == "vanguard":
		visual = VANGUARD_VISUAL.instantiate()
	else:
		visual = Node3D.new()
		visual.set_script(HUMAN_MODEL_SCRIPT)
		visual.set("model", models.get(character, "survivor"))
	secondary_id = str(PlayerProfile.loadout.weapon)
	primary_id = str(PlayerProfile.loadout.get("primary", "tufek"))
	if not ARSENAL.is_primary(primary_id):
		primary_id = "tufek"
	rifle_ammo = int(ARSENAL.gun(primary_id).mag)
	rifle_reserve = int(ARSENAL.gun(primary_id).reserve)
	visual.set("weapon", str(ARSENAL.gun(primary_id).model))
	visual.set("outfit", PlayerProfile.loadout.outfit)
	visual.set("melee_prop", true)
	var gun = get_node("WeaponPivot/Gun3D")
	gun.configure(primary_id)
	visual.name = "Visual"
	add_child(visual)
	if visual.has_method("sling"):
		visual.sling([str(ARSENAL.gun(primary_id).model), str(ARSENAL.gun(secondary_id).model)])

## Mağazada kıyafet ya da silah değiştirerek bedava şarjör alınamaz.
func change_loadout() -> void:
	var old_size := int(ARSENAL.gun(primary_id).mag)
	var mag := rifle_ammo
	var spare := rifle_reserve
	_apply_saved_character()
	var new_size := int(ARSENAL.gun(primary_id).mag)
	rifle_ammo = floori(float(mag * new_size) / old_size)
	rifle_reserve = floori(float(spare * new_size) / old_size)
	rifle_reload = 0.0
	reload_timer = 0.0
	heat = 0.0
	_bolt_delay = 0.0
	$WeaponPivot/Gun3D.configure(current_gun_id())
	_visual().set_weapon(str(current_gun().model))

func scoped() -> bool:
	return focused and weapon_slot == 0 and primary_id == "durbunlu" and roll_left <= 0.0 and rifle_reload <= 0.0 and _swap_left <= 0.0

func look_factor() -> float:
	return (0.22 if scoped() else 0.5) * MobileInputManager.aim_scale if focused else 1.0

func _find_hud() -> void:
	if local_slot > 0 and LocalGamepad.active:
		hud = null
		return
	hud = get_tree().get_first_node_in_group("hud")
	if hud:
		hud.set_health(health, max_health)

func _unhandled_input(event: InputEvent) -> void:
	if local_slot > 0 and LocalGamepad.active:
		return
	if dead or controls_locked:
		return
	if event is InputEventMouseMotion and not OS.has_feature("mobile"):
		var sensitivity:= 0.003 * look_factor()
		rotation.y -= event.relative.x * sensitivity
		$CameraPivot.rotation.x = clampf($CameraPivot.rotation.x - event.relative.y * sensitivity, deg_to_rad(-55), deg_to_rad(35))
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		toggle_focus()

func toggle_focus() -> void:
	if dead or controls_locked:
		return
	focused = not focused
	_notify("Hassas nişan" if focused else "Serbest nişan")

func current_gun() -> Dictionary:
	return ARSENAL.gun(primary_id if weapon_slot == 0 else secondary_id)

func current_primary_size() -> int:
	return int(ARSENAL.gun(primary_id).mag)

func current_gun_id() -> String:
	return primary_id if weapon_slot == 0 else secondary_id

## Silah kartı: [şarjördeki, şarjör boyu, yedek, dolum oranı (eksi: dolmuyor)]
func ammo_state(slot: int) -> Array:
	if slot == 0:
		var total:= float(ARSENAL.gun(primary_id).reload)
		return [rifle_ammo, int(ARSENAL.gun(primary_id).mag), rifle_reserve, 1.0 - rifle_reload / total if rifle_reload > 0.0 else -1.0]
	return [shotgun_ammo, MAG_SIZE, shotgun_reserve, 1.0 - reload_timer / SHELL_TIME if reload_timer > 0.0 else -1.0]

func swap_weapon() -> void:
	equip_slot(1 - weapon_slot)

func equip_slot(slot: int) -> void:
	if dead or controls_locked or slot == weapon_slot or roll_left > 0.0:
		return
	weapon_slot = slot
	rifle_reload = 0.0
	reload_timer = 0.0
	heat = 0.0
	_swap_left = 0.42
	$WeaponPivot/Gun3D.configure(current_gun_id())
	var visual:= _visual()
	if visual != null and visual.has_method("set_weapon"):
		visual.set_weapon(str(current_gun().model))
	_sfx("draw", -5.0)

## Eğilme: gövde ve kamera alçalır, siperin arkasında mermi üstten geçer.
func toggle_crouch() -> void:
	if dead or controls_locked or roll_left > 0.0:
		return
	set_crouch(not crouched)

func set_crouch(on: bool) -> void:
	if crouched == on:
		return
	crouched = on
	_sfx("cloth", -12.0)

func _update_posture(delta: float) -> void:
	var goal:= 1.28 if crouched or roll_left > 0.0 else 1.8
	if absf(goal - _body_height) < 0.001:
		return
	_body_height = move_toward(_body_height, goal, delta * 3.4)
	var body:= get_node_or_null("CollisionShape3D") as CollisionShape3D
	if body != null:
		(body.shape as CapsuleShape3D).height = _body_height
		body.position.y = _body_height * 0.5
	_pivot_base.y = 1.55 - (1.8 - _body_height) * 0.82

## Yuvarlanma: gidilen yöne atılır, kısa süre vurulmaz.
func roll() -> void:
	if dead or controls_locked or roll_left > 0.0 or not is_on_floor():
		return
	if stamina < ROLL_COST:
		_notify("Nefes nefesesin, biraz bekle")
		return
	var planar:= Vector3(velocity.x, 0, velocity.z)
	_roll_dir = planar.normalized() if planar.length() > 0.8 else - global_transform.basis.z
	stamina -= ROLL_COST
	roll_left = ROLL_TIME
	invulnerable = maxf(invulnerable, ROLL_TIME * 0.7)
	rifle_reload = 0.0
	reload_timer = 0.0
	var visual:= _visual()
	if visual != null and visual.has_method("roll"):
		var local:= global_transform.basis.inverse() * _roll_dir
		visual.roll(atan2( - local.x, - local.z), ROLL_TIME)
	_sfx("roll", -4.0)

## Hedef işaretinin açıklığı (radyan): dağılım, yürüyüş ve seri atış açar.
func aim_spread() -> float:
	var gun:= current_gun()
	var moving:= clampf(Vector2(velocity.x, velocity.z).length() / 8.0, 0.0, 1.0)
	if scoped():
		return (0.0016 + heat + moving * 0.016) * (0.58 if crouched else 1.0)
	return (float(gun.spread) + heat + moving * 0.012) * (0.38 if focused else 1.0) * (0.75 if crouched else 1.0)

func scan_area() -> void:
	if dead or controls_locked or scan_wait > 0.0:
		return
	scan_wait = SCAN_COOLDOWN
	scan_time = 4.0

	contacts.clear()
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if enemy is Node3D and not bool(enemy.get("dead")) and not enemy.is_queued_for_deletion() and global_position.distance_to(enemy.global_position) <= SCAN_RANGE:
			contacts.append(enemy.global_position)
	if NetworkManager.live and not NetworkManager.is_host:
		NetworkManager.team.use(5)
	else:
		var hit: Dictionary = $WeaponPivot/Gun3D.sight(self, camera)
		if order_focus(hit):
			return
	_notify("TARAMA  •  32 m içinde %d düşman" % contacts.size())

func order_focus(hit: Dictionary) -> bool:
	var foe := hit.get("collider") as Node3D
	if not is_instance_valid(foe) or not foe.is_in_group("enemies") or foe.dead:
		return false
	for unit in get_tree().get_nodes_in_group("allies"):
		if unit.has_method("mark"):
			unit.mark(foe)
	for ally in get_tree().get_nodes_in_group("player"):
		ally.show_marker(foe.global_position)
	if NetworkManager.live and NetworkManager.is_host:
		NetworkManager.cue.rpc("focus", 0, foe.global_position)
	return true

func show_marker(point: Vector3) -> void:
	squad_marker = point
	marker_left = 5.0
	_notify("EKİP  •  İşaretli hedefe odaklan")
	_sfx("radio", -12.0)

func _load_shell(delta: float) -> void:
	if reload_timer <= 0.0:
		return
	reload_timer = maxf(0.0, reload_timer - delta)
	if reload_timer > 0.0 or shotgun_reserve <= 0 or shotgun_ammo >= MAG_SIZE:
		return
	shotgun_ammo += 1
	shotgun_reserve -= 1
	_sfx("reload", -7.0)
	if shotgun_ammo < MAG_SIZE and shotgun_reserve > 0:
		reload_timer = SHELL_TIME
	else:
		_notify("Pompalı hazır")

func _visual() -> Node:
	return get_node_or_null("Visual")

func _sfx(sound: String, volume_db:= 0.0) -> void:
	var sfx:= get_node_or_null("/root/Sfx")
	if sfx != null:
		sfx.play(sound, volume_db)


func shake(amount: float) -> void:
	_shake = maxf(_shake, amount)

func on_hit_confirmed(kill: bool, head:= false) -> void:
	var director:= get_tree().get_first_node_in_group("director")
	if is_instance_valid(director) and director.has_method("hit_marker"):
		director.hit_marker(kill, head)

func _update_camera_fx(delta: float) -> void:
	var pivot:= get_node_or_null("CameraPivot") as Node3D
	if pivot == null:
		return
	_shake = maxf(0.0, _shake - delta * 2.8)
	var s:= _shake * _shake * (0.12 if MobileInputManager.low_motion else 1.0)
	_sway += delta * (1.0 + Vector2(velocity.x, velocity.z).length() * 1.35)
	var step:= clampf(Vector2(velocity.x, velocity.z).length() / 6.0, 0.0, 1.0) * (0.35 if focused else 1.0)
	var breath:= Vector3(sin(_sway * 0.9) * 0.004, sin(_sway * 1.7) * 0.005, 0.0)
	var walk:= Vector3(sin(_sway * 1.15) * 0.016, absf(sin(_sway * 1.15)) * -0.02, 0.0) * step
	if MobileInputManager.low_motion or scoped():
		walk *= 0.15
		breath *= 0.2
	pivot.position = _pivot_base + breath + walk + Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * s * 0.12
	_recoil = maxf(0.0, _recoil - delta * 4.5)
	if _climb > 0.0 and shotgun_timer <= 0.0 and _since_shot > 0.14:
		# Seri bitince namlu yavaşça eski yerine iner.
		var back:= minf(_climb, delta * 0.09)
		_climb -= back
		pivot.rotation.x = maxf(deg_to_rad(-55), pivot.rotation.x - back)
	if is_instance_valid(camera):
		camera.rotation.x = deg_to_rad(0.6 if MobileInputManager.low_motion else 3.2) * _recoil * _recoil

var _sway:= 0.0
var _since_shot:= 9.0
var _sprint_spent := false
var _bolt_delay := 0.0

func _process(delta: float) -> void:
	_smooth_camera_arm(delta)
	_auto_search()


func visual_ship_view() -> void:
	if not _ship_view or not is_instance_valid(camera):
		return
	var visual := _visual() as Node3D
	if is_instance_valid(visual):
		visual.visible=false
	var kind := str(current_gun().model)
	if _ship_weapon_id != kind:
		if is_instance_valid(_ship_weapon):
			_ship_weapon.queue_free()
		var scene := load(HUMAN_MODEL_SCRIPT.WEAPONS.get(kind, "res://assets/silahlar/%s.glb" % kind)) as PackedScene
		if scene != null:
			_ship_weapon=scene.instantiate() as Node3D
			camera.add_child(_ship_weapon)
			_ship_weapon_id=kind
	if is_instance_valid(_ship_weapon):
		if _view_sleeve == null:
			_create_view_sleeve()
		var walking := clampf(Vector2(velocity.x,velocity.z).length()/7.0,0.0,1.0)
		var motion := .14 if MobileInputManager.low_motion else 1.0
		var reload_fraction := float(ammo_state(weapon_slot)[3])
		var animation := sin(clampf(reload_fraction,0.0,1.0)*PI) if reload_fraction>=0 else 0.0
		var sway := Vector3(sin(_sway*1.15)*.012, cos(_sway*2.3)*.009, 0)*walking*motion*(.23 if focused else 1.0)
		var target := Vector3(.19 if not focused else .04,-.19-animation*.075,-.28+_recoil*.036)+sway
		_view_model_offset = _view_model_offset.lerp(target, .32)
		_view_model_roll = _view_model_roll.lerp(Vector3(-_recoil*.065-animation*.11, animation*.10,animation*-.26+sway.x*.5),.3)
		_ship_weapon.visible=not scoped() and not dead
		_ship_weapon.position=_view_model_offset
		_ship_weapon.rotation=_view_model_roll
		if is_instance_valid(_view_sleeve):
			_view_sleeve.visible=_ship_weapon.visible
			_view_sleeve.position=_view_model_offset+Vector3(.06,-.08,.07)
			_view_sleeve.rotation=_view_model_roll

# Stylized fictional sleeve detail for the optional camera. Purely visual; no weapon
# operation, aim ray, ammunition, input bindings, or saved data modified.
func _create_view_sleeve() -> void:
	_view_sleeve=Node3D.new()
	_view_sleeve.name="QualityViewSleeve"
	camera.add_child(_view_sleeve)
	var fabric := StandardMaterial3D.new()
	fabric.albedo_color=Color("#222b31")
	fabric.roughness=.90
	fabric.normal_enabled=_view_quality>0
	if _view_quality>0:
		fabric.normal_texture=preload("res://scripts/night_surface_detail.gd").grain()
		fabric.normal_scale=.23
	var cuff := StandardMaterial3D.new()
	cuff.albedo_color=Color("#566069")
	cuff.roughness=.81
	for i in range(2):
		var mesh:= CapsuleMesh.new()
		mesh.radial_segments=10 if _view_quality==0 else 14
		mesh.rings=4 if _view_quality==0 else 6
		mesh.radius=.049 if i==0 else .04
		mesh.height=.17 if i==0 else .07
		mesh.material=fabric if i==0 else cuff
		var part:=MeshInstance3D.new()
		part.mesh=mesh
		part.rotation.x=PI*.4
		part.position=Vector3(.045,-.045,.095 if i==0 else .035)
		part.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_view_sleeve.add_child(part)

func _smooth_camera_arm(delta: float) -> void:
	var arm:= get_node_or_null("CameraPivot/SpringArm3D") as SpringArm3D
	if arm == null or not is_instance_valid(camera):
		return
	if _ship_view:
		arm.spring_length=0.0
		camera.position=Vector3.ZERO
		visual_ship_view()
		return
	arm.spring_length = lerpf(arm.spring_length, 1.62 if focused else (2.55 if roll_left > 0.0 else 2.35), 1.0 - exp(-9.0 * delta))
	var hit:= arm.get_hit_length()
	if _camera_distance < 0.0 or hit < _camera_distance:
		_camera_distance = hit
	else:
		_camera_distance = lerpf(_camera_distance, hit, 1.0 - exp( - CAMERA_RETURN_SPEED * delta))
	camera.position = Vector3(0.0, 0.0, _camera_distance)

func _local_frozen() -> bool:
	var director := get_tree().get_first_node_in_group("director")
	return LocalGamepad.ready_count() < 2 or (is_instance_valid(director) and (bool(director.get("intro_active")) or bool(director.get("finished"))))

func _pad_local() -> bool:
	return local_slot > 0 and LocalGamepad.active

func _pressed(action: String) -> bool:
	return LocalGamepad.take(local_slot, action) if _pad_local() else Input.is_action_just_pressed(action)

func _held_action(action: String) -> bool:
	return LocalGamepad.held(local_slot, action) if _pad_local() else Input.is_action_pressed(action)

func _physics_process(delta: float) -> void:
	_update_camera_fx(delta)
	_update_posture(delta)
	if dead:
		velocity.x = 0.0
		velocity.z = 0.0
		if not is_on_floor():
			velocity.y -= 20.0 * delta
		move_and_slide()
		return
	if controls_locked or (_pad_local() and _local_frozen()):
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y = 0.0 if is_on_floor() else velocity.y - 20.0 * delta
		move_and_slide()
		var idle_visual:= _visual()
		if idle_visual != null and idle_visual.has_method("locomotion"):
			idle_visual.locomotion(0.0)
		return
	bat_timer = maxf(0.0, bat_timer - delta)
	shotgun_timer = maxf(0.0, shotgun_timer - delta)
	invulnerable = maxf(0.0, invulnerable - delta)
	_load_shell(delta)
	_load_magazine(delta)
	_since_shot += delta
	if _bolt_delay > 0.0:
		_bolt_delay = maxf(0.0, _bolt_delay - delta)
		if _bolt_delay == 0.0 and weapon_slot == 0 and rifle_reload <= 0.0:
			_sfx("bolt", -6.0)
	_swap_left = maxf(0.0, _swap_left - delta)
	heat = maxf(0.0, heat - delta * (0.03 if _since_shot < 0.18 else 0.11))
	scan_wait = maxf(0.0, scan_wait - delta)
	scan_time = maxf(0.0, scan_time - delta)
	marker_left = maxf(0.0, marker_left - delta)
	if _pad_local():
		var look := LocalGamepad.look(local_slot)
		var rate := 2.8 * look_factor()
		PadLook.apply_look(self, $CameraPivot, look, rate * MobileInputManager.touch_sensitivity / MobileInputManager.DEFAULT_SENSITIVITY, delta, MobileInputManager.invert_pad_vertical)
	if _pressed("focus_aim"):
		toggle_focus()
	if _pressed("scan_area"):
		scan_area()
	if InputMap.has_action("crouch") and _pressed("crouch"):
		toggle_crouch()
	if InputMap.has_action("swap_weapon") and _pressed("swap_weapon"):
		swap_weapon()
	var input:= LocalGamepad.move(local_slot) if _pad_local() else Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	var mobile_input:= get_node_or_null("/root/MobileInputManager")
	var touch_magnitude:= 0.0
	if not _pad_local() and OS.has_feature("mobile") and is_instance_valid(mobile_input):
		touch_magnitude = mobile_input.move_vector.length()
		if touch_magnitude > 0.01:
			input = mobile_input.move_vector


	var gamepad_sprint: bool = is_instance_valid(mobile_input) and mobile_input.has_method("is_sprint_requested") and mobile_input.is_sprint_requested()
	var wants_sprint: bool = (LocalGamepad.held(local_slot, "sprint") or input.length() >= 0.88) if _pad_local() else Input.is_key_pressed(KEY_SHIFT) or (OS.has_feature("mobile") and touch_magnitude >= 0.88) or gamepad_sprint
	# Yorulunca her karede koşu/yürüyüş arasında gidip gelme.
	if stamina <= 1.0:
		_sprint_spent = true
	elif stamina >= 28.0 or not wants_sprint:
		_sprint_spent = false
	var sprinting: bool = not focused and wants_sprint and input.length() > 0.08 and not _sprint_spent and roll_left <= 0.0
	if crouched and touch_magnitude > 0.0:
		sprinting = false
	if sprinting and crouched:
		set_crouch(false)
	if sprinting:
		stamina = maxf(0.0, stamina - 30.0 * delta)
	else:
		stamina = minf(100.0, stamina + 19.0 * delta)
	var current_speed:= move_speed * (0.58 if focused else (1.55 if sprinting else 1.0)) * (0.62 if crouched and not focused else 1.0)
	if not sprinting:
		current_speed *= lerpf(0.24, 1.0, clampf((input.length() - 0.08) / 0.80, 0.0, 1.0))
	if is_instance_valid(camera):
		var fov_target := 18.5 if scoped() else (38.0 if focused else (58.0 if sprinting and not MobileInputManager.low_motion else 52.0))
		camera.fov = lerpf(camera.fov, fov_target, 1.0 - exp(-12.0 * delta))
	var direction:= (global_transform.basis * Vector3(input.x, 0, input.y)).normalized()
	if roll_left > 0.0:
		roll_left = maxf(0.0, roll_left - delta)
		var push:= ROLL_SPEED * clampf(roll_left / ROLL_TIME * 2.2, 0.35, 1.0)
		velocity.x = _roll_dir.x * push
		velocity.z = _roll_dir.z * push
	elif input.length() > 0.08:
		var planar:= Vector2(velocity.x, velocity.z).move_toward(Vector2(direction.x, direction.z) * current_speed, move_speed * MOVE_ACCEL_FACTOR * delta)
		velocity.x = planar.x
		velocity.z = planar.y
		var gamepad_active: bool = _pad_local() or (is_instance_valid(mobile_input) and mobile_input.has_gamepad())
		if not OS.has_feature("mobile") and not gamepad_active and not focused and not _ship_view:
			rotation.y = lerp_angle(rotation.y, atan2( - direction.x, - direction.z), delta * 8.0)
	else:
		velocity.x = move_toward(velocity.x, 0.0, move_speed * 5.0 * delta)
		velocity.z = move_toward(velocity.z, 0.0, move_speed * 5.0 * delta)
	if not is_on_floor():
		velocity.y -= 20.0 * delta
	else:
		velocity.y = 0.0
	move_and_slide()
	_footsteps(delta, sprinting)
	var visual:= _visual()
	if visual != null and visual.has_method("locomotion"):
		visual.crouched = crouched
		visual.aiming = focused
		visual.aim_pitch = $CameraPivot.rotation.x
		visual.locomotion(Vector2(velocity.x, velocity.z).length(), false)
	if _pressed("attack"):
		use_bat()
	if _pressed("throw_molotov"):
		throw_molotov()
	if _pressed("fire_shotgun"):
		fire(true)
	elif _held_action("fire_shotgun"):
		fire(false)
	if _pressed("reload"):
		reload()
	if _pressed("toggle_flashlight"):
		toggle_flashlight()
	if _pressed("interact"):
		interact()
	if _pressed("use_first_aid"):
		use_first_aid()


var _stride:= 0.0

func _footsteps(delta: float, sprinting: bool) -> void:
	var speed:= Vector2(velocity.x, velocity.z).length()
	if not is_on_floor() or speed < 0.6:
		_stride = 0.0
		return
	_stride += speed * delta
	var stride_len:= 1.75 if sprinting else 1.3
	if _stride >= stride_len:
		_stride -= stride_len
		var sfx:= get_node_or_null("/root/Sfx")
		if sfx != null and sfx.has_method("step"):
			sfx.step(-24.0 if crouched else (-11.0 if sprinting else -14.0))
			var map := get_tree().get_first_node_in_group("karakol_map")
			if is_instance_valid(map):
				var weather: String = str(map.plan.weather)
				if weather in ["rain","storm"]:
					sfx.play("wet_step", -24.0 if crouched else -18.0)
					var layer: Node = preload("res://scripts/iz_katmani.gd").of(get_tree().current_scene)
					if layer != null: layer.splash(global_position + Vector3.UP*.055)
				elif bool(map.is_ship):
					sfx.play("deck_step", -25.0 if crouched else -20.0)


## Bir birim: ikinci silaha bir fişek, ana silaha beş mermi.
const ROUNDS_PER_SHELL:= 5

func add_ammo(amount: int) -> void:
	var rounds := amount * (1 if primary_id == "durbunlu" else ROUNDS_PER_SHELL)
	shotgun_reserve += amount
	rifle_reserve += rounds
	_sfx("pickup", -8.0)
	_notify("+%d mermi, +%d %s" % [rounds, amount, "tabanca mermisi" if secondary_id in ["pistol", "kartal50"] else "kartuş"])

func add_first_aid(amount: int) -> void:
	var overflow: int = $InventoryManager.add_item("first_aid", amount)
	if overflow < amount:
		_sfx("pickup", -8.0)
		_notify("İlk yardım kiti bulundu")

func add_molotov(amount: int) -> void:
	var overflow: int = $InventoryManager.add_item("molotov", amount)
	if overflow < amount:
		_notify("Molotof bulundu")


const AUTO_SEARCH_DISTANCE:= 1.9

func _auto_search() -> void:
	if dead or controls_locked or (NetworkManager.in_match and not NetworkManager.is_host):
		return
	for container in get_tree().get_nodes_in_group("loot_containers"):
		if not is_instance_valid(container) or bool(container.searched) or bool(container.searching):
			continue
		var offset: Vector3 = global_position - container.global_position
		if Vector2(offset.x, offset.z).length() <= AUTO_SEARCH_DISTANCE:
			container.begin_search(self)
			_notify("Sandık açılıyor... yanında bekle")
			return

func interact() -> void:
	if dead or controls_locked:
		return
	if NetworkManager.live and not NetworkManager.is_host:
		NetworkManager.team.use(4)
		return
	var nearest: Node3D
	var nearest_distance:= 2.8
	for container in get_tree().get_nodes_in_group("loot_containers"):
		if not is_instance_valid(container) or bool(container.searched):
			continue
		var offset: Vector3 = global_position - container.global_position
		var distance:= Vector2(offset.x, offset.z).length()
		if distance < nearest_distance:
			nearest = container
			nearest_distance = distance
	if nearest:
		var model:= _visual()
		if model != null and model.has_method("trigger_interact") and not nearest.searched:
			model.trigger_interact()
		if nearest.searched:
			_notify("Bu sandık zaten arandı")
		elif nearest.searching:
			_notify("Sandık aranıyor...")
		else:
			nearest.begin_search(self)
			_notify("Sandık aranıyor... 2 saniye")
	else:
		roll()

func use_first_aid() -> void:
	if dead:
		return
	if health >= max_health:
		_notify("Sağlığın zaten dolu")
		return
	var bag:= $InventoryManager
	if bag.consume("first_aid"):
		if NetworkManager.live and not NetworkManager.is_host:
			NetworkManager.team.use(3)
		health = minf(max_health, health + FIRST_AID_HEAL)
		if is_instance_valid(hud):
			hud.set_health(health, max_health)
		_notify("İlk yardım kullanıldı: +45 sağlık")
	else:
		_notify("İlk yardım kitin yok")

func craft_item(recipe_id: String) -> void:
	if $InventoryManager.craft(recipe_id):
		_notify("Üretildi: " + str($InventoryManager.RECIPES[recipe_id].name))
	else:
		_notify("Malzeme yetersiz veya çanta dolu")

func toggle_flashlight() -> void:
	flashlight.toggle()
	flashlight_on = flashlight.is_on
	var mobile_input:= get_node_or_null("/root/MobileInputManager")
	if is_instance_valid(mobile_input):
		mobile_input.is_flashlight_on = flashlight_on
	_notify("Fener açık — düşman görüşü arttı" if flashlight_on else "Fener kapalı — gizlilik aktif")

func use_bat() -> void:
	if dead or controls_locked or bat_timer > 0.0 or roll_left > 0.0:
		return
	bat_timer = BAT_COOLDOWN
	rifle_reload = 0.0
	var visual:= get_node_or_null("Visual")
	if is_instance_valid(visual) and visual.has_method("trigger_swing"):
		visual.trigger_swing()
	_sfx("swing", -3.0)
	if NetworkManager.live:
		NetworkManager.team.use(1)
		if not NetworkManager.is_host:
			return
	var target:= _nearest_enemy(BAT_RANGE, true)
	var damage:= BAT_DAMAGE * bat_damage_mult
	if bat_durability <= 0.0:
		damage = 8.0
	if target:
		target.take_damage(damage, true)
		if target.has_method("knockback"):
			target.knockback(global_position, 5.0)
		var was_intact:= bat_durability > 0.0
		bat_durability = maxf(0.0, bat_durability - 0.5)
		if randf() < STUN_CHANCE:
			target.stun(1.0)
		_sfx("hit" if was_intact else "punch", -1.0)
		shake(0.35)

		if was_intact and bat_durability <= 0.0:
			_notify("Sopa kırıldı — yumruk: 8 hasar")

func throw_molotov() -> void:
	if dead:
		return
	if not $InventoryManager.consume("molotov"):
		_notify("Molotof kalmadı")
		return
	if NetworkManager.live and not NetworkManager.is_host:
		NetworkManager.team.use(2)
		return
	var bottle:= MOLOTOV_SCENE.instantiate()
	get_tree().current_scene.add_child(bottle)
	bottle.global_position = global_position + Vector3(0, 1.1, 0) - global_transform.basis.z * 0.8
	bottle.launch( - global_transform.basis.z, 16.0)
	var thrower:= _visual()
	if thrower != null and thrower.has_method("throw_item"):
		thrower.throw_item()
	_sfx("swing", -6.0)

## Ateş düğmesi. "pressed": bu karede basıldı; tek atışlı silah basılı tutunca sürmez.
func fire(pressed:= true) -> void:
	if weapon_slot == 0:
		fire_rifle(pressed)
	elif pressed:
		fire_shotgun()

func reload() -> void:
	if weapon_slot == 0:
		reload_rifle()
	else:
		reload_shotgun()

func fire_rifle(pressed:= true) -> void:
	if dead or controls_locked or rifle_reload > 0.0 or roll_left > 0.0 or _swap_left > 0.0:
		return
	if rifle_ammo <= 0:
		if rifle_reserve > 0:
			reload_rifle()
		elif pressed:
			_sfx("dry", -4.0)
			if shotgun_ammo + shotgun_reserve > 0:
				_notify("Mermi bitti, ikinci silaha geçildi")
				equip_slot(1)
			else:
				_notify("Mermi bitti!")
		return
	var gun:= get_node_or_null("WeaponPivot/Gun3D")
	if not is_instance_valid(gun):
		return
	if not pressed and not bool(current_gun().auto):
		return
	if not gun.fire(self, camera, focused):
		return
	var stats:= current_gun()
	rifle_ammo -= 1
	if primary_id == "durbunlu" and rifle_ammo > 0:
		_bolt_delay = 0.4
	heat = minf(HEAT_MAX, heat + float(stats.bloom))
	_after_shot(stats)
	if rifle_ammo == 0:
		reload_rifle()

## Atışın ortak hissi: ses, tepme, namlunun yükselmesi, titreşim.
func _after_shot(stats: Dictionary) -> void:
	_since_shot = 0.0
	var visual:= _visual()
	if visual != null and visual.has_method("trigger_shoot"):
		visual.trigger_shoot(true)
	_sfx(str(stats.sound), 0.0)
	var kick:= float(stats.kick) * (0.55 if focused else 1.0) * (0.75 if crouched else 1.0)
	shake(clampf(kick * 0.75, 0.16, 0.7))
	_recoil = maxf(_recoil, minf(1.0, kick + 0.15))
	var climb:= 0.0085 * kick
	if _climb < 0.09:
		_climb += climb * 0.8
		$CameraPivot.rotation.x = minf($CameraPivot.rotation.x + climb, deg_to_rad(35))
	rotation.y += randf_range(-0.0035, 0.0035) * kick
	buzz(12 if bool(stats.auto) else 28)

func buzz(ms: int) -> void:
	if OS.has_feature("mobile") and MobileInputManager.vibration:
		Input.vibrate_handheld(ms)

var _tempo:= 1.0

func _gergin() -> bool:
	for foe in get_tree().get_nodes_in_group("enemies"):
		if foe is Node3D and not bool(foe.get("dead")) and (foe as Node3D).global_position.distance_squared_to(global_position) < 400.0:
			return true
	return false

func reload_rifle() -> void:
	var gun:= ARSENAL.gun(primary_id)
	if dead or rifle_reload > 0.0 or rifle_ammo >= int(gun.mag) or rifle_reserve <= 0 or roll_left > 0.0:
		return
	# Yakında düşman varken eller hızlanır, sakinken şarjör rahat değişir.
	_tempo = 1.28 if _gergin() else 0.92
	rifle_reload = float(gun.reload)
	_reload_steps = 0
	var visual:= _visual()
	if visual != null and visual.has_method("trigger_reload"):
		visual.trigger_reload(rifle_reload / _tempo)

func _load_magazine(delta: float) -> void:
	if rifle_reload <= 0.0:
		return
	var gun:= ARSENAL.gun(primary_id)
	var before:= 1.0 - rifle_reload / float(gun.reload)
	rifle_reload = maxf(0.0, rifle_reload - delta * _tempo)
	var done:= 1.0 - rifle_reload / float(gun.reload)
	for step in [[0.2, "mag_out"], [0.62, "mag_in"], [0.86, "bolt"]]:
		if before < float(step[0]) and done >= float(step[0]):
			_sfx(str(step[1]), -4.0)
	if rifle_reload <= 0.0:
		var load_count:= mini(int(gun.mag) - rifle_ammo, rifle_reserve)
		rifle_ammo += load_count
		rifle_reserve -= load_count

func fire_shotgun() -> void:
	if weapon_slot != 1:
		equip_slot(1)
		_swap_left = 0.0
	if dead or controls_locked or roll_left > 0.0 or _swap_left > 0.0 or shotgun_timer > 0.0 or (reload_timer > 0.0 and shotgun_ammo == 0):
		return
	if shotgun_ammo <= 0:
		if shotgun_reserve > 0:
			reload_shotgun()
		else:
			_notify("Mermi bitti!")
		return
	var gun:= get_node_or_null("WeaponPivot/Gun3D")
	if not is_instance_valid(gun) or not gun.fire(self, camera, focused):
		return
	var was_reloading:= reload_timer > 0.0
	reload_timer = 0.0
	shotgun_timer = gun.interval
	shotgun_ammo -= 1
	_after_shot(ARSENAL.gun(secondary_id))
	if shotgun_ammo == 0 and not was_reloading:
		reload_shotgun()

func reload_shotgun() -> void:
	if dead or reload_timer > 0.0 or shotgun_ammo >= MAG_SIZE or shotgun_reserve <= 0:
		return
	if weapon_slot != 1:
		equip_slot(1)
	reload_timer = SHELL_TIME
	var reload_visual:= _visual()
	if reload_visual != null and reload_visual.has_method("trigger_reload"):
		reload_visual.trigger_reload()
	_sfx("reload", -6.0)
	_notify("Dolduruluyor…")

func take_damage(amount: float, source:= Vector3.INF) -> void:
	if dead or invulnerable > 0.0:
		return
	health = maxf(0.0, health - amount)
	invulnerable = 0.65
	buzz(70)
	_sfx("hurt", -6.0)
	if not is_instance_valid(hud):
		_find_hud()
	if is_instance_valid(hud):
		hud.set_health(health, max_health)
	var director:= get_tree().get_first_node_in_group("director")
	if is_instance_valid(director):
		director.on_player_hit(amount)
		if source.is_finite():
			director.show_attack_direction(source - global_position)
	shake(0.5)
	if health <= 0.0:
		_die()
		return
	var visual:= _visual()
	if visual != null and visual.has_method("trigger_hit") and randf() < 0.5:
		visual.trigger_hit()
	var saver:= get_node_or_null("/root/SaveManager")
	if is_instance_valid(saver):
		saver.request_save()

func _die() -> void:
	dead = true
	crouched = false
	_sfx("death", -3.0)
	_notify("ARINMA SENİ ALDI")
	var visual:= _visual()
	if visual != null and visual.has_method("die"):
		visual.die()
	var director:= get_tree().get_first_node_in_group("director")
	if is_instance_valid(director):
		director.player_died()

func _nearest_enemy(max_range: float, frontal: bool = false) -> Node:
	var nearest: Node
	var best:= max_range
	var forward:= - global_transform.basis.z
	for enemy in get_tree().get_nodes_in_group("enemies"):
		if not is_instance_valid(enemy):
			continue
		var to_enemy: Vector3 = enemy.global_position - global_position
		to_enemy.y = 0.0
		var distance:= to_enemy.length()
		if distance >= best:
			continue
		if frontal and distance > 0.6 and forward.dot(to_enemy / distance) < 0.2:
			continue
		best = distance
		nearest = enemy
	return nearest

func _notify(message: String) -> void:
	if _pad_local():
		LocalGamepad.notice(local_slot, message)
		return
	if not is_instance_valid(hud):
		_find_hud()
	if is_instance_valid(hud):
		hud.show_message(message)
