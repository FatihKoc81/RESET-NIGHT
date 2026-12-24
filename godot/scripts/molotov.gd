extends Area3D

@export var fire_damage_per_second := 15.0
@export var fire_duration := 5.0
var velocity := Vector3.ZERO
var flying := true
var age := 0.0
var burning := false
var burn_time := 0.0
## Düşman molotofu: oyuncuyu ve ekibini yakar, düşeceği yer havadayken yerde kızarır.
var hostile := false
var fuse := 0.9
var _hurt := 0.0
var _burn_damage := 6.0
var _mark: MeshInstance3D
static var _mark_mesh: PlaneMesh

func lob_at(point: Vector3, damage: float) -> void:
    hostile = true
    _burn_damage = damage
    fuse = clampf(global_position.distance_to(point) / 11.0, 0.8, 1.35)
    velocity = (point - global_position) / fuse + Vector3.UP * 7.5 * fuse
    fire_duration = 4.0
    var ring := SphereShape3D.new()
    ring.radius = 2.1
    $CollisionShape3D.shape = ring
    if _mark_mesh == null:
        _mark_mesh = PlaneMesh.new()
        _mark_mesh.size = Vector2(4.2, 4.2)
        var glow := StandardMaterial3D.new()
        glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
        glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
        glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
        glow.albedo_color = Color(1.0, 0.2, 0.05, 0.75)
        var disc := GradientTexture2D.new()
        var g := Gradient.new()
        g.offsets = PackedFloat32Array([0.0, 0.78, 0.9, 1.0])
        g.colors = PackedColorArray([Color(1, 1, 1, 0.18), Color(1, 1, 1, 0.25), Color(1, 1, 1, 1), Color(1, 1, 1, 0)])
        disc.gradient = g
        disc.fill = GradientTexture2D.FILL_RADIAL
        disc.fill_from = Vector2(0.5, 0.5)
        disc.fill_to = Vector2(1.0, 0.5)
        glow.albedo_texture = disc
        _mark_mesh.material = glow
    _mark = MeshInstance3D.new()
    _mark.mesh = _mark_mesh
    _mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    get_parent().add_child(_mark)
    _mark.global_position = Vector3(point.x, 0.05, point.z)

func _exit_tree() -> void:
    if is_instance_valid(_mark):
        _mark.queue_free()

func _burn_people(delta: float) -> void:
    _hurt -= delta
    if _hurt > 0.0:
        return
    _hurt = 0.7
    for body in get_overlapping_bodies():
        if body.is_in_group("player") or body.is_in_group("teammates"):
            body.take_damage(_burn_damage, global_position)
        elif body.is_in_group("allies"):
            body.take_damage(_burn_damage)
        elif body.has_method("burn"):
            body.burn(_burn_damage)

func launch(direction: Vector3, speed: float) -> void:
    velocity = direction.normalized() * speed + Vector3.UP * 5.0

func _physics_process(delta: float) -> void:
    age += delta
    if flying:
        velocity.y -= 15.0 * delta
        global_position += velocity * delta
        if age >= fuse or global_position.y <= 0.2:
            _ignite()
    elif burning:
        burn_time += delta
        if NetworkManager.in_match and not NetworkManager.is_host:
            if burn_time >= fire_duration:
                queue_free()
            return
        if hostile:
            _burn_people(delta)
            if burn_time >= fire_duration:
                queue_free()
            return
        for body in get_overlapping_bodies():
            if body.is_in_group("enemies") and body.has_method("take_damage"):
                body.take_damage(fire_damage_per_second * delta, true)
            elif body.has_method("burn"):
                body.burn(fire_damage_per_second * delta)
        if burn_time >= fire_duration:
            queue_free()

func _ignite() -> void:
    flying = false
    burning = true
    velocity = Vector3.ZERO
    global_position.y = 0.2
    if NetworkManager.live and NetworkManager.is_host:
        NetworkManager.cue.rpc("fire",0,global_position)
    $Bottle.visible = false
    $CollisionShape3D.disabled = false
    collision_mask = 7 if hostile else 3
    if is_instance_valid(_mark):
        _mark.queue_free()
    monitoring = true
    $FuseLight.light_energy = 3.0
    var sfx := get_node_or_null("/root/Sfx")
    if sfx != null:
        sfx.play_at("glass", global_position, 2.0)
        sfx.play_at("fire_burst", global_position, 0.0)
        if sfx.has_method("loop_at"):
            sfx.loop_at("fire", self, -4.0, 20.0)
    _spawn_flames()

func _spawn_flames() -> void:
    var flames := CPUParticles3D.new()
    flames.amount = 40
    flames.lifetime = 0.9
    flames.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
    flames.emission_sphere_radius = 1.6
    flames.direction = Vector3.UP
    flames.spread = 12.0
    flames.initial_velocity_min = 1.2
    flames.initial_velocity_max = 2.6
    flames.gravity = Vector3.ZERO
    var piece := QuadMesh.new()
    piece.size = Vector2(0.7, 0.9)
    var fire_material := StandardMaterial3D.new()
    fire_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    fire_material.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
    fire_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
    fire_material.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
    fire_material.vertex_color_use_as_albedo = true
    var glow := GradientTexture2D.new()
    var g := Gradient.new()
    g.set_color(0, Color(1, 1, 1, 1))
    g.set_color(1, Color(1, 1, 1, 0))
    glow.gradient = g
    glow.fill = GradientTexture2D.FILL_RADIAL
    glow.fill_from = Vector2(0.5, 0.5)
    glow.fill_to = Vector2(1.0, 0.5)
    fire_material.albedo_texture = glow
    piece.material = fire_material
    flames.mesh = piece
    var ramp := Gradient.new()
    ramp.set_color(0, Color(1.0, 0.85, 0.4, 1.0))
    ramp.set_color(1, Color(0.6, 0.08, 0.0, 0.0))
    flames.color_ramp = ramp
    add_child(flames)
    flames.emitting = true
