extends RefCounted
## Standard Godot/Android HID: up = negative Y; down = positive Y.
## Per-axis filtering avoids cross-axis drift; never discard the input sign.
const DEADZONE := 0.18
const MIN_PITCH := -55.0
const MAX_PITCH := 35.0

static func signed_axis(raw: float) -> float:
	var bounded := clampf(raw, -1.0, 1.0)
	return signf(bounded) * maxf(0.0, absf(bounded) - DEADZONE) / (1.0 - DEADZONE)

static func apply_look(body: Node3D, pivot: Node3D, raw: Vector2, speed: float, delta: float, invert_vertical := false) -> void:
	var x := signed_axis(raw.x)
	var y := signed_axis(raw.y)
	if invert_vertical:
		y = -y
	body.rotation.y -= x * speed * delta
	# Godot cameras face -Z. Positive X rotation aims their sight vector upward.
	pivot.rotation.x = clampf(pivot.rotation.x - y * speed * 0.72 * delta, deg_to_rad(MIN_PITCH), deg_to_rad(MAX_PITCH))
