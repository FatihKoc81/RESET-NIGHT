extends Control
## Sol alt yüzen joystick: parmağın değdiği yer merkez olur; kamera sürüklemesi MobileInputManager'da.

const RADIUS := 70.0
var _touch_index := -1
var _contact := Vector2.ZERO
var _origin := Vector2.ZERO
var _current := Vector2.ZERO
var _input_manager: Node

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    _input_manager = get_node_or_null("/root/MobileInputManager")
    queue_redraw()

func _home() -> Vector2:
    var screen_size := get_viewport_rect().size
    return Vector2(maxf(screen_size.x * 0.14, RADIUS + 40.0), screen_size.y * 0.74)

func _input(event: InputEvent) -> void:
    if not is_visible_in_tree() or not OS.has_feature("mobile") or not is_instance_valid(_input_manager):
        return
    var screen_size := get_viewport_rect().size
    if event is InputEventScreenTouch:
        if event.pressed:
            if not get_tree().paused and event.position.x < screen_size.x * 0.40 and event.position.y > screen_size.y * 0.48 and _touch_index == -1:
                _touch_index = event.index
                # Merkez parmağın altına gelir (ekran kenarına taşmadan).
                _origin = Vector2(clampf(event.position.x, RADIUS + 12.0, screen_size.x * 0.40), clampf(event.position.y, screen_size.y * 0.48, screen_size.y - RADIUS - 12.0))
                _contact = event.position
                _update_move(event.position)
                queue_redraw()
        elif event.index == _touch_index:
            _touch_index = -1
            _input_manager.move_vector = Vector2.ZERO
            queue_redraw()
    elif event is InputEventScreenDrag and event.index == _touch_index:
        _current = event.position
        _update_move(event.position)
        queue_redraw()

func _update_move(point: Vector2) -> void:
    # Görsel merkez kenarda içeri taşınsa bile ilk temas nötr kalır.
    var motion := stick_vector(point - _contact)
    _input_manager.move_vector = motion
    _current = _origin + motion * RADIUS

static func stick_vector(offset: Vector2) -> Vector2:
    const DEAD := 0.10
    var amount := minf(1.0, offset.length() / RADIUS)
    if amount <= DEAD:
        return Vector2.ZERO
    # Koşu sınırı ve tam hız için dış halkayı doğrusal bırak.
    if amount < 0.88:
        amount = remap(amount, DEAD, 0.88, 0.0, 0.88)
    return offset.normalized() * amount

func _notification(what: int) -> void:
    if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_PAUSED or (what == NOTIFICATION_VISIBILITY_CHANGED and not is_visible_in_tree()):
        _touch_index = -1
        if is_instance_valid(_input_manager):
            _input_manager.move_vector = Vector2.ZERO
        queue_redraw()

func _draw() -> void:
    var active := _touch_index != -1
    if not active and MobileInputManager.floating_stick:
        return
    var center := _origin if active else _home()
    var knob := _current if active else center
    var a := 1.0 if active else 0.7
    var plate: Texture2D = preload("res://scripts/touch_button.gd").plate("tus.png")
    var wide := RADIUS / 0.8
    draw_texture_rect(plate, Rect2(center - Vector2(wide, wide), Vector2(wide, wide) * 2.0), false, Color(1, 1, 1, 0.75 * a))
    # Yön okları: basılan yöndeki parlar.
    var push := (knob - center) / RADIUS
    for i in range(4):
        var dir := Vector2.UP.rotated(PI * 0.5 * float(i))
        var side := Vector2(-dir.y, dir.x)
        var tip := center + dir * (RADIUS - 9.0)
        var lit := clampf(push.dot(dir), 0.0, 1.0)
        draw_colored_polygon(PackedVector2Array([tip, tip - dir * 9.0 + side * 9.0, tip - dir * 6.0, tip - dir * 9.0 - side * 9.0]), Color(1.0, 0.9 - lit * 0.2, 0.82 - lit * 0.5, (0.35 + lit * 0.65) * a))
    var sprint := push.length() >= 0.88
    var ball: Texture2D = preload("res://scripts/touch_button.gd").plate("tus_basili.png" if sprint else "tus.png")
    draw_texture_rect(ball, Rect2(knob - Vector2(37, 37), Vector2(74, 74)), false, Color(1, 1, 1, a))
    if sprint:
        preload("res://scripts/hud_icons.gd").draw_icon(self, "kos", knob, 17.0, Color("#ffd391"))
