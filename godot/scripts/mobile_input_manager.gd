extends Node


const DEFAULT_SENSITIVITY:= 0.005
const PadLook := preload("res://scripts/gamepad_look.gd")
const SETTINGS_PATH:= "user://mobile_settings.cfg"


const LOOK_SMOOTHING:= 38.0
const PITCH_MIN:= -55.0
const PITCH_MAX:= 35.0
var move_vector: Vector2 = Vector2.ZERO
var is_flashlight_on:= true
var touch_sensitivity:= DEFAULT_SENSITIVITY
var vibration:= true
var invert_pad_vertical := false
## Hedef işareti düşmanın üstündeyken tüfek kendiliğinden atar.
var auto_fire:= false
var aim_scale := 1.0
var gyro_aim := false
var gyro_scale := 0.85
var low_motion := false
var assist := true
var floating_stick := false
var left_trigger := true
var _look_touch:= -1
var _player: Node3D
var _camera_pivot: Node3D
var _active_gamepad:= -1
var _pending_look:= Vector2.ZERO
var _last_gamepad_name:= ""
var _event_pad := -1
var _event_look := Vector2.ZERO
var _native_pad_audit := false
var _android_extended_guids: Dictionary = {}
# Godot 4.6.3's stock Android mapping, with only digital trigger aliases added.
# Keep exact analog/hat/digital-direction paths from the bundled controller DB.
const ANDROID_GENERIC_PAD := "leftx:a0,lefty:a1,dpdown:h0.4,rightstick:b8,rightshoulder:b10,rightx:a2,start:b6,righty:a3,dpleft:h0.8,lefttrigger:a4,x:b2,dpup:h0.1,back:b4,leftstick:b7,leftshoulder:b9,y:b3,a:b0,dpright:h0.2,righttrigger:a5,b:b1,dpup:b11,dpdown:b12,dpleft:b13,dpright:b14,lefttrigger:b15,righttrigger:b16,platform:Android,"

func _ready() -> void:
	_native_pad_audit = OS.has_feature("android") and OS.is_debug_build() and FileAccess.file_exists("user://rn_native_input_audit.enabled")
	if _native_pad_audit:
		var observer := NativePadAudit.new()
		observer.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(observer)
	_load_settings()
	_install_gamepad_mappings()
	Input.joy_connection_changed.connect(_on_joy_connection_changed)
	_refresh_gamepad()

func _process(delta: float) -> void:
	if LocalGamepad.active:
		_pending_look = Vector2.ZERO
		_event_look = Vector2.ZERO
		_event_pad = -1
		return
	_apply_pending_look(delta)
	if gyro_aim and OS.has_feature("mobile") and not has_gamepad():
		_find_camera()
		if _can_look() and _player.focused:
			_apply_gyro(Input.get_gyroscope(), delta)
	# Normal HID devices use the current signed axes. Event-only adapters use
	# the same signed values and respect explicit zero/release events.
	var look := _event_look if _active_gamepad < 0 else Vector2(
		Input.get_joy_axis(_active_gamepad, JOY_AXIS_RIGHT_X),
		Input.get_joy_axis(_active_gamepad, JOY_AXIS_RIGHT_Y)
	)
	if look.length_squared() > 0.0:
		_find_camera()
		if _can_look():
			var sensitivity_scale:= touch_sensitivity / DEFAULT_SENSITIVITY
			var turn_speed: float = 2.8 * sensitivity_scale * _player.look_factor()
			PadLook.apply_look(_player, _camera_pivot, look, turn_speed, delta, invert_pad_vertical)

func _input(event: InputEvent) -> void:
	if not LocalGamepad.active and event is InputEventJoypadMotion and event.device >= 0 and (event.axis == JOY_AXIS_RIGHT_X or event.axis == JOY_AXIS_RIGHT_Y):
		if _event_pad < 0 and absf(event.axis_value) > PadLook.DEADZONE:
			_event_pad = event.device
		if event.device == _event_pad:
			if event.axis == JOY_AXIS_RIGHT_X:
				_event_look.x = event.axis_value
			else:
				_event_look.y = event.axis_value
	if LocalGamepad.active or not OS.has_feature("mobile"):
		return
	var screen_size:= get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		if event.pressed:


			var in_stick: bool = event.position.x < screen_size.x * 0.4 and event.position.y > screen_size.y * 0.48
			if not in_stick and _look_touch == -1:
				_look_touch = event.index
				_find_camera()
		elif event.index == _look_touch:
			_look_touch = -1
			# Son sürüklemeyi kaybetmeden kamera kuyruğunu bitir.
			if event.canceled:
				_pending_look = Vector2.ZERO
			else:
				finish_drag()
	elif event is InputEventScreenDrag and event.index == _look_touch:
		_rotate_camera(event.relative)


# Jiroskop hızı radyan/sn. Küçük durağan sensör sapmalarını ve dönüş sıçramalarını at.
func _apply_gyro(rate: Vector3, delta: float) -> void:
	if not rate.is_finite() or not _can_look() or not _player.focused:
		return
	var axes := Vector2(rate.y, rate.x)
	if axes.length_squared() < 0.000225:
		return
	var turn := axes.limit_length(4.0) * minf(delta, 0.05) * gyro_scale
	if _player.scoped():
		turn *= 0.48
	_player.rotation.y += turn.x
	_camera_pivot.rotation.x = clampf(_camera_pivot.rotation.x + turn.y, deg_to_rad(PITCH_MIN), deg_to_rad(PITCH_MAX))

func _install_gamepad_mappings() -> void:
	_bind_axis("move_left", JOY_AXIS_LEFT_X, -1.0)
	_bind_axis("move_right", JOY_AXIS_LEFT_X, 1.0)
	_bind_axis("move_forward", JOY_AXIS_LEFT_Y, -1.0)
	_bind_axis("move_back", JOY_AXIS_LEFT_Y, 1.0)
	_bind_button("attack", JOY_BUTTON_X)
	_bind_button("interact", JOY_BUTTON_A)
	_bind_button("focus_aim", JOY_BUTTON_RIGHT_STICK)
	_bind_button("scan_area", JOY_BUTTON_DPAD_RIGHT)
	_bind_button("reload", JOY_BUTTON_B)
	_bind_button("toggle_inventory", JOY_BUTTON_Y)
	_bind_button("toggle_flashlight", JOY_BUTTON_LEFT_SHOULDER)
	_bind_button("toggle_flashlight", JOY_BUTTON_DPAD_UP)
	_bind_button("throw_molotov", JOY_BUTTON_RIGHT_SHOULDER)
	_bind_button("use_first_aid", JOY_BUTTON_DPAD_DOWN)
	_bind_button("sprint", JOY_BUTTON_LEFT_STICK)
	_bind_button("pause_game", JOY_BUTTON_START)
	_bind_axis("fire_shotgun", JOY_AXIS_TRIGGER_RIGHT, 1.0)
	_bind_axis("attack", JOY_AXIS_TRIGGER_LEFT, 1.0)
	# Android's Godot handler emits these raw button IDs for digital
	# L2/R2 on pads with no analog trigger axes. Retain analog bindings.
	if OS.has_feature("android"):
		_bind_button("attack", JOY_BUTTON_MISC1)
		_bind_button("fire_shotgun", JOY_BUTTON_PADDLE1)
	_bind_button("crouch", JOY_BUTTON_BACK)
	_bind_button("swap_weapon", JOY_BUTTON_DPAD_LEFT)

	_bind_button("ui_accept", JOY_BUTTON_A)
	_bind_button("ui_cancel", JOY_BUTTON_B)
	_bind_button("ui_up", JOY_BUTTON_DPAD_UP)
	_bind_button("ui_down", JOY_BUTTON_DPAD_DOWN)
	_bind_button("ui_left", JOY_BUTTON_DPAD_LEFT)
	_bind_button("ui_right", JOY_BUTTON_DPAD_RIGHT)

# Debug fixture only (explicit local marker, never enabled by normal users).
# Record canonical native gamepad events and actual InputMap action state.
class NativePadAudit extends Node:
	func _input(event: InputEvent) -> void:
		if not (event is InputEventJoypadButton or event is InputEventJoypadMotion):
			return
		var actions: Array[String] = []
		for action in ["interact", "reload", "attack", "toggle_inventory", "toggle_flashlight", "throw_molotov", "sprint", "focus_aim", "pause_game", "crouch", "scan_area", "use_first_aid", "swap_weapon", "fire_shotgun", "ui_accept", "ui_cancel", "ui_up", "ui_down", "ui_left", "ui_right"]:
			if event.is_action(action):
				actions.append("%s:%d" % [action, int(Input.is_action_pressed(action))])
		var scene := str(get_tree().current_scene.scene_file_path) if is_instance_valid(get_tree().current_scene) else ""
		if event is InputEventJoypadButton:
			print("RN_NATIVE_PAD scene=", scene, " device=", event.device, " button=", event.button_index, " pressed=", int(event.pressed), " actions=", ",".join(actions))
		elif event.axis == JOY_AXIS_TRIGGER_LEFT or event.axis == JOY_AXIS_TRIGGER_RIGHT or event.axis == JOY_AXIS_RIGHT_X or event.axis == JOY_AXIS_RIGHT_Y:
			print("RN_NATIVE_PAD scene=", scene, " device=", event.device, " axis=", event.axis, " value=", event.axis_value, " actions=", ",".join(actions))

func _bind_button(action: String, button_index: int) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for existing in InputMap.action_get_events(action):
		if existing is InputEventJoypadButton and existing.button_index == button_index:
			return
	var event:= InputEventJoypadButton.new()
	event.device = -1
	event.button_index = button_index
	InputMap.action_add_event(action, event)

func _bind_axis(action: String, axis_index: int, direction: float) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for existing in InputMap.action_get_events(action):
		if existing is InputEventJoypadMotion and existing.axis == axis_index and signf(existing.axis_value) == direction:
			return
	var event:= InputEventJoypadMotion.new()
	event.device = -1
	event.axis = axis_index
	event.axis_value = direction
	InputMap.action_add_event(action, event)

func _on_joy_connection_changed(device: int, connected: bool) -> void:
	if not connected and device == _event_pad:
		_event_pad = -1
		_event_look = Vector2.ZERO
	_refresh_gamepad()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_PAUSED:
		_look_touch = -1
		move_vector = Vector2.ZERO
		_event_look = Vector2.ZERO
		_pending_look = Vector2.ZERO
		# Oyun duraklatılınca kol bağlı sayılmaya devam eder; yalnızca hareket sıfırlanır.
		# Aksi halde yalnız olay gönderen kollarda ekran dokunmatik düzene döner.
		if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
			_event_pad = -1

func _extend_unknown_android_pad(device: int) -> void:
	if not OS.has_feature("android") or Input.is_joy_known(device):
		return
	var guid := Input.get_joy_guid(device)
	if guid.is_empty() or _android_extended_guids.has(guid):
		return
	var name := Input.get_joy_name(device).replace(",", " ")
	# Exact same real Godot device and standard native mapping path. The
	# fallback preserves all normal analog axes and native directional hats.
	Input.add_joy_mapping(guid + "," + name + "," + ANDROID_GENERIC_PAD, true)
	_android_extended_guids[guid] = true
	if _native_pad_audit:
		print("RN_NATIVE_ANDROID_FALLBACK device=", device, " guid=", guid, " digital=L2/R2 analog=preserved")

func _refresh_gamepad() -> void:
	var pads:= Input.get_connected_joypads()
	for device in pads:
		_extend_unknown_android_pad(device)
	_active_gamepad = int(pads[0]) if not pads.is_empty() else -1
	_last_gamepad_name = Input.get_joy_name(_active_gamepad) if _active_gamepad >= 0 else ""
	if _active_gamepad >= 0:
		print("RESET NIGHT gamepad connected: ", _last_gamepad_name)

func is_sprint_requested() -> bool:
	if InputMap.has_action("sprint") and Input.is_action_pressed("sprint"):
		return true
	if _active_gamepad < 0:
		return false
	var stick:= Vector2(
		Input.get_joy_axis(_active_gamepad, JOY_AXIS_LEFT_X),
		Input.get_joy_axis(_active_gamepad, JOY_AXIS_LEFT_Y)
	)
	return stick.length() >= 0.88

func get_gamepad_name() -> String:
	return _last_gamepad_name

func has_gamepad() -> bool:
	return _active_gamepad >= 0 or _event_pad >= 0

func _find_camera() -> void:
	if not is_instance_valid(_player):
		_player = get_tree().get_first_node_in_group("player")
	if is_instance_valid(_player):
		_camera_pivot = _player.get_node_or_null("CameraPivot")

## Ateş düğmesinde sürüklenen parmak da nişanı çevirir.
func look_by(relative: Vector2) -> void:
	_rotate_camera(relative)

func _rotate_camera(relative: Vector2) -> void:
	_find_camera()
	if not _can_look():
		_pending_look = Vector2.ZERO
		return
	_pending_look += relative * touch_sensitivity * _player.look_factor()


func finish_drag() -> void:
	_apply_pending_look(0.0, true)

func _apply_pending_look(delta: float, flush := false) -> void:
	if _pending_look.length_squared() < 1e-07:
		_pending_look = Vector2.ZERO
		return
	if not _can_look():
		_pending_look = Vector2.ZERO
		return
	var step:= _pending_look if flush else _pending_look * (1.0 - exp(-LOOK_SMOOTHING * delta))
	_pending_look -= step
	_player.rotation.y -= step.x
	_camera_pivot.rotation.x = clampf(_camera_pivot.rotation.x - step.y, deg_to_rad(PITCH_MIN), deg_to_rad(PITCH_MAX))

func _can_look() -> bool:
	if not is_instance_valid(_player) or not is_instance_valid(_camera_pivot):
		return false

	return not get_tree().paused and not bool(_player.get("dead")) and not bool(_player.get("controls_locked"))

func set_touch_sensitivity(value: float) -> void:
	touch_sensitivity = clampf(value, 0.001, 0.015)
	var config:= ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value("touch", "sensitivity", touch_sensitivity)
	config.save(SETTINGS_PATH)

func set_option(key: String, on: bool) -> void:
	set(key, on)
	var config:= ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value("touch", key, on)
	config.save(SETTINGS_PATH)

func set_scale(key: String, value: float) -> void:
	if key not in ["aim_scale", "gyro_scale"]:
		return
	value = clampf(value, 0.25, 2.0)
	set(key, value)
	var config := ConfigFile.new()
	config.load(SETTINGS_PATH)
	config.set_value("touch", key, value)
	config.save(SETTINGS_PATH)

func _load_settings() -> void:
	var config:= ConfigFile.new()
	if config.load(SETTINGS_PATH) == OK:
		touch_sensitivity = clampf(float(config.get_value("touch", "sensitivity", DEFAULT_SENSITIVITY)), 0.001, 0.015)
		for key in ["gyro_aim", "low_motion", "assist", "floating_stick", "left_trigger"]:
			set(key, bool(config.get_value("touch", key, get(key))))
		aim_scale = clampf(float(config.get_value("touch", "aim_scale", 1.0)), 0.25, 2.0)
		gyro_scale = clampf(float(config.get_value("touch", "gyro_scale", 0.85)), 0.25, 2.0)
		vibration = bool(config.get_value("touch", "vibration", true))
		auto_fire = bool(config.get_value("touch", "auto_fire", false))
		invert_pad_vertical = bool(config.get_value("touch", "invert_pad_vertical", false))
