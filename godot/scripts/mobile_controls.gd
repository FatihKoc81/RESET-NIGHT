extends Control
## Sol alt yüzen joystick: parmağın değdiği yer merkez olur; kamera sürüklemesi MobileInputManager'da.

const RADIUS := 70.0
var _touch_index := -1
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
    if not OS.has_feature("mobile") or not is_instance_valid(_input_manager):
        return
    var screen_size := get_viewport_rect().size
    if event is InputEventScreenTouch:
        if event.pressed:
            if not get_tree().paused and event.position.x < screen_size.x * 0.40 and event.position.y > screen_size.y * 0.48 and _touch_index == -1:
                _touch_index = event.index
                # Merkez parmağın altına gelir (ekran kenarına taşmadan).
                _origin = Vector2(clampf(event.position.x, RADIUS + 12.0, screen_size.x * 0.40), clampf(event.position.y, screen_size.y * 0.48, screen_size.y - RADIUS - 12.0))
                _current = event.position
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
    var delta := point - _origin
    _input_manager.move_vector = (delta / RADIUS).limit_length(1.0)
    _current = _origin + delta.limit_length(RADIUS)

func _draw() -> void:
    if not OS.has_feature("mobile"):
        return
    var active := _touch_index != -1
    var center := _origin if active else _home()
    var knob := _current if active else center
    # Boştayken de belirgin: koyu halka, ince parlak çerçeve ve gri topuz.
    var a := 1.0 if active else 0.8
    draw_circle(center, RADIUS, Color(0.03, 0.04, 0.06, 0.42 * a))
    draw_arc(center, RADIUS, 0.0, TAU, 64, Color(0.9, 0.92, 0.95, 0.55 * a), 2.5, true)
    draw_arc(center, RADIUS - 7.0, 0.0, TAU, 64, Color(0.9, 0.92, 0.95, 0.12 * a), 1.0, true)
    draw_circle(knob, 28.0, Color(0.78, 0.8, 0.84, 0.62 * a))
    draw_arc(knob, 28.0, 0.0, TAU, 48, Color(1.0, 1.0, 1.0, 0.85 * a), 2.0, true)
