extends CharacterBody3D
## Diğer oyuncu için tek gövde. Kamera, yerel envanter ve kullanıcı girdisi bulunmaz.
const MODEL := preload("res://scripts/human_model.gd")
const GUN := preload("res://scenes/weapons/Gun3D.tscn")
var member_id := 0
var slot := 0
var dead := false
var health := 100.0
var flashlight_on := true
var visual: Node3D
var gun: Node3D
var tag: Label3D
var invulnerable := 0.0
var bat_wait := 0.0
var fire_wait := 0.0
var heal_wait := 0.0
var scan_wait := 0.0
var respawn_left := 0.0
var destination: Vector3
var heading := 0.0
var last_input := 0

func _ready() -> void:
	add_to_group("teammates")
	collision_layer = 4
	collision_mask = 1
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = .39
	cap.height = 1.8
	shape.shape = cap
	shape.position.y = .9
	add_child(shape)
	visual = MODEL.new()
	visual.model = ["survivor","swat","defender_f","raider_punk_f"][slot]
	visual.weapon = "tufek"
	visual.mate = true
	visual.mask_style = -2
	add_child(visual)
	gun = GUN.instantiate()
	gun.position = Vector3(.33,1.25,-.32)
	add_child(gun)
	gun.configure("tufek")
	tag = Label3D.new()
	tag.position.y = 2.19
	tag.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	tag.font_size = 32
	tag.outline_size = 7
	tag.pixel_size = .0042
	tag.modulate = Color("#75f8e0")
	add_child(tag)
	destination = position
	heading = rotation.y
	_set_tag()

func _set_tag() -> void:
	tag.text = "EKİP %02d   •   %d" % [slot+1,roundi(health)] if not dead else "EKİP %02d   •   YARALI" % (slot+1)
	tag.modulate = Color("#ff946d" if dead else "#75f8e0")

func _physics_process(delta: float) -> void:
	invulnerable = maxf(0,invulnerable-delta)
	bat_wait = maxf(0,bat_wait-delta)
	fire_wait = maxf(0,fire_wait-delta)
	heal_wait = maxf(0,heal_wait-delta)
	scan_wait = maxf(0,scan_wait-delta)
	if dead:
		return
	var old := position
	if NetworkManager.is_host:
		var move := (destination-position).limit_length(9.0*delta)
		var hit := move_and_collide(move)
		if hit:
			move_and_collide(hit.get_remainder().slide(hit.get_normal()))
	else:
		position = position.lerp(destination,1.0-exp(-18.0*delta))
	rotation.y = lerp_angle(rotation.y,heading,1.0-exp(-30.0*delta))
	velocity = (position-old) / maxf(.001,delta)
	visual.locomotion(velocity.length())

func take_damage(amount: float, source := Vector3.ZERO) -> void:
	if not NetworkManager.is_host or dead or invulnerable>0.0:
		return
	invulnerable = .65
	set_life(maxf(0,health-amount))
	NetworkManager.cue.rpc_id(member_id,"hurt",roundi(amount),source)
	if dead:
		respawn_left = 9.0

func set_life(value: float) -> void:
	if is_equal_approx(health,value):
		return
	if value <= 0 and not dead:
		dead = true
		visual.die()
	elif dead and value > 0:
		dead = false
		visual.revive()
	elif value < health:
		visual.trigger_hit()
	health = value
	_set_tag()
