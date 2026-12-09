extends Area3D

const FIRE := preload("res://scripts/fire_fx.gd")
const FX := preload("res://scripts/fx.gd")

@export var fire_damage_per_second := 15.0
@export var fire_duration := 5.0
var velocity := Vector3.ZERO
var flying := true
var age := 0.0
var burning := false
var burn_time := 0.0

func launch(direction: Vector3, speed: float) -> void:
    velocity = direction.normalized() * speed + Vector3.UP * 5.0

func _physics_process(delta: float) -> void:
    age += delta
    if flying:
        velocity.y -= 15.0 * delta
        global_position += velocity * delta
        if age >= 0.9 or global_position.y <= 0.2:
            _ignite()
    elif burning:
        burn_time += delta
        for body in get_overlapping_bodies():
            if body.is_in_group("enemies") and body.has_method("take_damage"):
                body.take_damage(fire_damage_per_second * delta)
            elif body.has_method("burn"):
                body.burn(fire_damage_per_second * delta)
        if burn_time >= fire_duration:
            queue_free()

func _ignite() -> void:
    flying = false
    burning = true
    velocity = Vector3.ZERO
    global_position.y = 0.2
    $Bottle.visible = false
    $CollisionShape3D.disabled = false
    collision_mask = 3
    monitoring = true
    $FuseLight.light_energy = 3.0
    _spawn_flames()

func _spawn_flames() -> void:
    # Yere yayılan yangın: birkaç küçük alev odağı + yanık izi.
    for i in 5:
        var angle := float(i) / 5.0 * TAU + randf() * 0.6
        var dist := 0.0 if i == 0 else randf_range(0.5, 1.3)
        var fire := FIRE.create(0.75 if i == 0 else randf_range(0.4, 0.6), i == 0, false)
        add_child(fire)
        fire.position = Vector3(cos(angle) * dist, -0.2, sin(angle) * dist)
    var scorch := Decal.new()
    scorch.texture_albedo = FX._splat()
    scorch.modulate = Color(0.05, 0.04, 0.035, 0.9)
    scorch.size = Vector3(3.6, 1.0, 3.6)
    add_child(scorch)
    scorch.position = Vector3(0, -0.2, 0)
