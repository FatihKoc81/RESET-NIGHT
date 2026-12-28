extends Node
## Gamepad Plus: a room on this device only. Godot device ID is the identity;
## never use the wildcard InputMap actions for either player's gameplay.
signal seats_changed
const DEADZONE := 0.18
const JOIN_DEADZONE := 0.28
const JOIN_THRESHOLD := 0.68
const JOIN_HOLD := 0.13
const STICK_AXES := [JOY_AXIS_LEFT_X, JOY_AXIS_LEFT_Y, JOY_AXIS_RIGHT_X, JOY_AXIS_RIGHT_Y]
var _native_ids: Array[int] = []
var _join_axis: Dictionary = {}
var _join_blocked: Dictionary = {}
var _join_buttons: Dictionary = {}
var _observed: Dictionary = {}
var _last_event := "Henüz giriş alınmadı"
var _notify_time := 0.0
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
	_native_ids.assign(connected)
	Input.joy_connection_changed.connect(_joy_change)
func begin_join() -> void:
	joining = true
	active = false
	seats = [-1, -1]
	clear_inputs()
	_join_axis.clear()
	_join_blocked.clear()
	_join_buttons.clear()
	_observed.clear()
	_last_event = "Henüz giriş alınmadı"
	_notify_time = 0.0
	_sync_devices()
	for device in _native_ids:
		_baseline(device)
	seats_changed.emit()
func activate() -> bool:
	if ready_count() != 2:
		return false
	joining = false
	active = true
	_join_axis.clear()
	clear_inputs()
	return true
func stop() -> void:
	active = false
	joining = false
	seats = [-1, -1]
	actors.clear()
	_join_axis.clear()
	_join_blocked.clear()
	_join_buttons.clear()
	_notices.clear()
	clear_inputs()
	seats_changed.emit()
func _baseline(device: int) -> void:
	# A stick already held before opening the page must return to centre once.
	var blocked: Dictionary = {}
	for axis in STICK_AXES:
		if absf(Input.get_joy_axis(device, axis)) > JOIN_DEADZONE:
			blocked[axis] = true
	_join_blocked[device] = blocked
	var buttons: Dictionary = {}
	for index in range(JOY_BUTTON_MAX):
		if Input.is_joy_button_pressed(device, index):
			buttons[index] = true
	_join_buttons[device] = buttons

func _joy_change(device: int, online: bool) -> void:
	if device < 0:
		return
	if online:
		if not connected.has(device):
			connected.append(device)
			_baseline(device)
		seats_changed.emit()
	else:
		connected.erase(device)
		_observed.erase(device)
		_join_axis.erase(device)
		_join_blocked.erase(device)
		_join_buttons.erase(device)
		var slot := seats.find(device)
		if slot >= 0:
			seats[slot] = -1
			_clear_slot(slot + 1)
		seats_changed.emit()

func _sync_devices() -> void:
	var actual := Input.get_connected_joypads()
	for device in actual:
		if not connected.has(device):
			_joy_change(device, true)
	for device in _native_ids:
		if not actual.has(device):
			_joy_change(device, false)
	_native_ids.assign(actual)

func _register_event(device: int, summary: String) -> void:
	# An actual Godot joystick input can reach the game before the connection
	# callback/list on some Android adapters; it still has its own device ID.
	if not connected.has(device):
		connected.append(device)
		_join_blocked[device] = {}
		_join_buttons[device] = {}
	_observed[device] = true
	_last_event = "Son giriş: Kol %d • %s" % [device + 1, summary]
	if _notify_time <= 0.0:
		_notify_time = 0.12

func detected_count() -> int:
	return connected.size()

func diagnostic_text() -> String:
	var names: Array[String] = []
	for device in connected:
		var label := Input.get_joy_name(device)
		if label.length() > 16:
			label = label.left(14) + "…"
		names.append("Kol %d%s" % [device + 1, " (" + label + ")" if not label.is_empty() else ""])
	var detail := "Algılanan ayrı kol: %d" % connected.size()
	if not names.is_empty():
		detail += "  •  " + ", ".join(names)
	detail += "\n" + _last_event
	if connected.size() < 2:
		detail += "\nİki ayrı cihaz gerekir; aynı kimlik ikinci oyuncu olamaz."
	return detail

func _join_button(device: int, index: int, pressed: bool) -> bool:
	var gate: Dictionary = _join_buttons.get(device, {})
	var was := bool(gate.get(index, false))
	gate[index] = pressed
	_join_buttons[device] = gate
	return pressed and not was and join_device(device)

func _join_motion(device: int, axis: int, value: float) -> void:
	if not STICK_AXES.has(axis):
		return
	var blocked: Dictionary = _join_blocked.get(device, {})
	if absf(value) <= JOIN_DEADZONE:
		blocked.erase(axis)
		_join_blocked[device] = blocked
		if _join_axis.has(device) and int(_join_axis[device].axis) == axis:
			_join_axis.erase(device)
		return
	if blocked.has(axis) or absf(value) < JOIN_THRESHOLD:
		if _join_axis.has(device) and int(_join_axis[device].axis) == axis:
			_join_axis.erase(device)
		return
	if not _join_axis.has(device):
		_join_axis[device] = {"axis": axis, "time": 0.0}

func _process(delta: float) -> void:
	if not (joining or active):
		return
	_sync_devices()
	# Poll Android-visible pads as a fallback when individual events are swallowed
	# by device-specific mappings. Never synthesize a second device from one ID.
	for device in _native_ids:
		if seats.has(device) or ready_count() == 2:
			continue
		for index in range(JOY_BUTTON_MAX):
			if _join_button(device, index, Input.is_joy_button_pressed(device, index)):
				_register_event(device, "Tuş %d" % index)
				break
		if seats.has(device):
			continue
		for axis in STICK_AXES:
			var value := Input.get_joy_axis(device, axis)
			_join_motion(device, axis, value)
			if absf(value) >= JOIN_THRESHOLD:
				_register_event(device, "Analog")
	for device in _join_axis.keys():
		if seats.has(device) or not connected.has(device):
			_join_axis.erase(device)
			continue
		var candidate: Dictionary = _join_axis[device]
		candidate.time = float(candidate.time) + delta
		if float(candidate.time) >= JOIN_HOLD:
			_join_axis.erase(device)
			join_device(device)
	if _notify_time > 0.0:
		_notify_time -= delta
		if _notify_time <= 0.0:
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
	_join_axis.erase(device)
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
	if not (joining or active) or not (event is InputEventJoypadButton or event is InputEventJoypadMotion):
		return
	var device := event.device
	if device < 0:
		return
	var at := seats.find(device)
	var waiting := at < 0 and ready_count() < 2
	if event is InputEventJoypadButton:
		if waiting or joining:
			if event.pressed:
				_register_event(device, "Tuş %d" % event.button_index)
			elif not connected.has(device):
				return
			if waiting and _join_button(device, event.button_index, event.pressed):
				get_viewport().set_input_as_handled()
				return
			if joining and ready_count() < 2:
				get_viewport().set_input_as_handled()
				return
		if not active or at < 0:
			return
		var a: String = str(BUTTONS.get(event.button_index, ""))
		# Generic Android digital trigger buttons, alongside the analog path.
		if OS.has_feature("android") and a.is_empty():
			if event.button_index == JOY_BUTTON_MISC1:
				a = "attack"
			elif event.button_index == JOY_BUTTON_PADDLE1:
				a = "fire_shotgun"
		if not a.is_empty():
			_set_action(at + 1, a, event.pressed)
	elif event is InputEventJoypadMotion:
		if waiting:
			if absf(event.axis_value) > JOIN_DEADZONE:
				_register_event(device, "Analog %d" % event.axis)
			if connected.has(device):
				_join_motion(device, event.axis, event.axis_value)
			get_viewport().set_input_as_handled()
			return
		if joining and ready_count() < 2:
			get_viewport().set_input_as_handled()
			return
		if not active or at < 0:
			return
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
	# Raw signed axes; both single player and local split use the same per-axis filter.
	if not active or slot < 1 or slot > 2 or seats[slot - 1] < 0:
		return Vector2.ZERO
	var axes: Dictionary = _axis.get(slot, {})
	return Vector2(float(axes.get(JOY_AXIS_RIGHT_X, 0.0)), float(axes.get(JOY_AXIS_RIGHT_Y, 0.0)))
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

