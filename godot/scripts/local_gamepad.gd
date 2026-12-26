extends Node
## Gamepad Plus: a room on this device only. Godot device ID is the identity;
## never use the wildcard InputMap actions for either player's gameplay.
signal seats_changed
const DEADZONE := 0.18
var active := false
var joining := false
var seats: Array[int] = [-1, -1]
var connected: Array[int] = []
var actors: Dictionary = {}
var _axis: Dictionary = {}
var _held: Dictionary = {}
var _edge: Dictionary = {}
var _notices: Dictionary = {}
const BUTTONS := {
	JOY_BUTTON_A: "interact", JOY_BUTTON_X: "attack", JOY_BUTTON_B: "reload",
	JOY_BUTTON_Y: "toggle_inventory", JOY_BUTTON_RIGHT_STICK: "focus_aim",
	JOY_BUTTON_DPAD_RIGHT: "scan_area", JOY_BUTTON_DPAD_UP: "toggle_flashlight",
	JOY_BUTTON_LEFT_SHOULDER: "toggle_flashlight", JOY_BUTTON_RIGHT_SHOULDER: "throw_molotov",
	JOY_BUTTON_DPAD_DOWN: "use_first_aid", JOY_BUTTON_LEFT_STICK: "sprint",
	JOY_BUTTON_START: "pause_game", JOY_BUTTON_BACK: "crouch", JOY_BUTTON_DPAD_LEFT: "swap_weapon"
}
func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	connected.assign(Input.get_connected_joypads())
	Input.joy_connection_changed.connect(_joy_change)
func begin_join() -> void:
	joining = true
	active = false
	seats = [-1, -1]
	clear_inputs()
	seats_changed.emit()
func activate() -> bool:
	if ready_count() != 2:
		return false
	joining = false
	active = true
	clear_inputs()
	return true
func stop() -> void:
	active = false
	joining = false
	seats = [-1, -1]
	actors.clear()
	_notices.clear()
	clear_inputs()
	seats_changed.emit()
func _joy_change(device: int, online: bool) -> void:
	if online:
		if not connected.has(device):
			connected.append(device)
	else:
		connected.erase(device)
		var slot := seats.find(device)
		if slot >= 0:
			seats[slot] = -1
			_clear_slot(slot + 1)
		seats_changed.emit()
func ready_count() -> int:
	return int(seats[0] >= 0 and connected.has(seats[0])) + int(seats[1] >= 0 and connected.has(seats[1]))
func join_device(device: int) -> bool:
	if not (joining or active) or not connected.has(device) or seats.has(device):
		return false
	var at := seats.find(-1)
	if at < 0:
		return false
	seats[at] = device
	_clear_slot(at + 1)
	seats_changed.emit()
	return true
func seat_name(slot: int) -> String:
	if slot < 1 or slot > 2:
		return ""
	var d := seats[slot - 1]
	if d < 0 or not connected.has(d):
		return "KOL BEKLENİYOR"
	var n := Input.get_joy_name(d)
	if n.length() > 26:
		n = n.left(23) + "…"
	return "KOL %d · %s" % [d + 1, n] if not n.is_empty() else "KOL %d" % (d + 1)
func _input(event: InputEvent) -> void:
	if not (joining or active):
		return
	var device := event.device
	var at := seats.find(device)
	if event is InputEventJoypadButton:
		if event.pressed and event.button_index == JOY_BUTTON_A and at < 0 and join_device(device):
			get_viewport().set_input_as_handled()
			return
		if not active or at < 0:
			return
		var a: String = str(BUTTONS.get(event.button_index, ""))
		if not a.is_empty():
			_set_action(at + 1, a, event.pressed)
	elif event is InputEventJoypadMotion and active and at >= 0:
		var slot := at + 1
		if not _axis.has(slot):
			_axis[slot] = {}
		_axis[slot][event.axis] = clampf(event.axis_value, -1.0, 1.0)
		if event.axis == JOY_AXIS_TRIGGER_RIGHT:
			_set_action(slot, "fire_shotgun", event.axis_value > 0.45)
		elif event.axis == JOY_AXIS_TRIGGER_LEFT:
			_set_action(slot, "attack", event.axis_value > 0.45)
func _set_action(slot: int, action: String, down: bool) -> void:
	if not _held.has(slot):
		_held[slot] = {}
	if not _edge.has(slot):
		_edge[slot] = {}
	if down and not bool(_held[slot].get(action, false)):
		_edge[slot][action] = true
	_held[slot][action] = down
func _clear_slot(slot: int) -> void:
	_axis.erase(slot)
	_held.erase(slot)
	_edge.erase(slot)
func clear_inputs() -> void:
	_axis.clear()
	_held.clear()
	_edge.clear()
func _vector(slot: int, x_axis: int, y_axis: int) -> Vector2:
	if not active or slot < 1 or slot > 2 or seats[slot - 1] < 0:
		return Vector2.ZERO
	var axes: Dictionary = _axis.get(slot, {})
	var v := Vector2(float(axes.get(x_axis, 0)), float(axes.get(y_axis, 0))).limit_length(1.0)
	var mag := v.length()
	return Vector2.ZERO if mag <= DEADZONE else v.normalized() * ((mag - DEADZONE) / (1.0 - DEADZONE))
func move(slot: int) -> Vector2:
	return _vector(slot, JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y)
func look(slot: int) -> Vector2:
	return _vector(slot, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y)
func held(slot: int, action: String) -> bool:
	return active and bool(_held.get(slot, {}).get(action, false))
func take(slot: int, action: String) -> bool:
	if not active or not bool(_edge.get(slot, {}).get(action, false)):
		return false
	_edge[slot].erase(action)
	return true
func take_any(action: String) -> int:
	var winner := 0
	for slot in [1, 2]:
		if take(slot, action) and winner == 0:
			winner = slot
	return winner
func actor(slot: int) -> Node3D:
	return actors.get(slot) if is_instance_valid(actors.get(slot)) else null
func notice(slot: int, text: String) -> void:
	_notices[slot] = [text, Time.get_ticks_msec() + 3000]
func message(slot: int) -> String:
	var pair: Array = _notices.get(slot, ["", 0])
	return str(pair[0]) if Time.get_ticks_msec() < int(pair[1]) else ""

