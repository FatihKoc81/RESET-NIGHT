extends RefCounted


static func draw_icon(ci: CanvasItem, name: String, c: Vector2, s: float, col: Color) -> void:
	match name:
		"focus", "scan":
			ci.draw_arc(c, s * 0.78, 0, TAU, 40, col, 2.0, true)
			if name == "focus":
				for axis in [Vector2.UP, Vector2.DOWN, Vector2.LEFT, Vector2.RIGHT]:
					ci.draw_line(c + axis * s * 0.46, c + axis * s, col, 2.0, true)
				ci.draw_circle(c, 2.0, col)
			else:
				ci.draw_arc(c, s * 0.4, 0, TAU, 24, col, 1.0, true)
				ci.draw_line(c, c + Vector2(0.55, -0.55) * s, col, 2.0)
				ci.draw_circle(c + Vector2(-0.42, 0.26) * s, 2.5, col)
		"bat":
			_bat(ci, c, s, col)
		"shotgun":
			_shotgun(ci, c, s, col)
		"molotov":
			_molotov(ci, c, s, col)
		"reload":
			_reload(ci, c, s, col)
		"flashlight":
			_flashlight(ci, c, s, col)
		"medkit":
			_medkit(ci, c, s, col)
		"search":
			_search(ci, c, s, col)
		"pause":
			ci.draw_rect(Rect2(c + Vector2(-0.5, -0.6) * s, Vector2(0.32, 1.2) * s), col, true)
			ci.draw_rect(Rect2(c + Vector2(0.18, -0.6) * s, Vector2(0.32, 1.2) * s), col, true)
		"bag":
			_bag(ci, c, s, col)

static func _poly(ci: CanvasItem, c: Vector2, s: float, pts: Array, col: Color) -> void:
	var out:= PackedVector2Array()
	for p in pts:
		out.append(c + (p as Vector2) * s)
	ci.draw_colored_polygon(out, col)

static func _bat(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	var h:= c + Vector2(-0.78, 0.78) * s
	var t:= c + Vector2(0.66, -0.66) * s
	var n:= Vector2(1, 1).normalized()
	var w0:= 0.07 * s
	var w1:= 0.2 * s
	ci.draw_colored_polygon(PackedVector2Array([h + n * w0, t + n * w1, t - n * w1, h - n * w0]), col)
	ci.draw_circle(t, w1, col)
	ci.draw_circle(h, 0.12 * s, col)

	for f in [0.55, 0.7, 0.85]:
		var p:= h.lerp(t, f)
		var w:= lerpf(w0, w1, f) + 0.14 * s
		ci.draw_line(p - n * w, p + n * w, col, maxf(1.5, 0.07 * s))

static func _shotgun(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	ci.draw_rect(Rect2(c + Vector2(-1.0, -0.26) * s, Vector2(1.5, 0.13) * s), col, true)
	ci.draw_rect(Rect2(c + Vector2(-0.62, -0.12) * s, Vector2(0.42, 0.16) * s), col, true)
	ci.draw_rect(Rect2(c + Vector2(0.0, -0.3) * s, Vector2(0.46, 0.34) * s), col, true)
	_poly(ci, c, s, [Vector2(0.44, -0.24), Vector2(1.0, -0.1), Vector2(1.0, 0.34), Vector2(0.72, 0.34), Vector2(0.44, 0.04)], col)
	_poly(ci, c, s, [Vector2(0.16, 0.04), Vector2(0.3, 0.04), Vector2(0.24, 0.3), Vector2(0.12, 0.3)], col)

static func _molotov(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	ci.draw_rect(Rect2(c + Vector2(-0.3, -0.05) * s, Vector2(0.6, 0.95) * s), col, true)
	ci.draw_circle(c + Vector2(0, -0.05) * s, 0.3 * s, col)
	ci.draw_rect(Rect2(c + Vector2(-0.11, -0.5) * s, Vector2(0.22, 0.4) * s), col, true)
	var fire:= Color(1.0, 0.55, 0.16, col.a)
	ci.draw_circle(c + Vector2(0.02, -0.68) * s, 0.17 * s, fire)
	_poly(ci, c, s, [Vector2(-0.15, -0.72), Vector2(0.14, -1.08), Vector2(0.19, -0.7)], fire)

static func _reload(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	var r:= 0.6 * s
	ci.draw_arc(c, r, - PI * 0.35, PI * 1.45, 32, col, maxf(2.0, 0.17 * s), true)
	var tip:= c + Vector2(cos( - PI * 0.35), sin( - PI * 0.35)) * r
	ci.draw_colored_polygon(PackedVector2Array([tip + Vector2(-0.34, -0.06) * s, tip + Vector2(0.2, -0.24) * s, tip + Vector2(0.1, 0.3) * s]), col)

static func _flashlight(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:

	ci.draw_rect(Rect2(c + Vector2(-0.95, -0.15) * s, Vector2(0.66, 0.3) * s), col, true)
	_poly(ci, c, s, [Vector2(-0.3, -0.18), Vector2(0.02, -0.34), Vector2(0.02, 0.34), Vector2(-0.3, 0.18)], col)
	var w:= maxf(1.5, 0.11 * s)
	ci.draw_line(c + Vector2(0.2, -0.3) * s, c + Vector2(0.62, -0.66) * s, col, w)
	ci.draw_line(c + Vector2(0.26, 0.0) * s, c + Vector2(0.86, 0.0) * s, col, w)
	ci.draw_line(c + Vector2(0.2, 0.3) * s, c + Vector2(0.62, 0.66) * s, col, w)

static func _medkit(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	ci.draw_arc(c + Vector2(0, -0.5) * s, 0.24 * s, PI, TAU, 12, col, maxf(1.5, 0.1 * s), true)
	ci.draw_rect(Rect2(c + Vector2(-0.8, -0.48) * s, Vector2(1.6, 1.15) * s), col, true)
	var red:= Color(0.86, 0.2, 0.2, col.a)
	ci.draw_rect(Rect2(c + Vector2(-0.12, -0.32) * s, Vector2(0.24, 0.84) * s), red, true)
	ci.draw_rect(Rect2(c + Vector2(-0.42, -0.02) * s, Vector2(0.84, 0.24) * s), red, true)

static func _search(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	ci.draw_arc(c + Vector2(-0.16, -0.16) * s, 0.48 * s, 0.0, TAU, 32, col, maxf(2.0, 0.16 * s), true)
	ci.draw_line(c + Vector2(0.2, 0.2) * s, c + Vector2(0.78, 0.78) * s, col, maxf(3.0, 0.24 * s))

static func _bag(ci: CanvasItem, c: Vector2, s: float, col: Color) -> void:
	ci.draw_arc(c + Vector2(0, -0.42) * s, 0.26 * s, PI, TAU, 12, col, maxf(1.5, 0.12 * s), true)
	ci.draw_rect(Rect2(c + Vector2(-0.62, -0.42) * s, Vector2(1.24, 1.22) * s), col, true)
	var cut:= Color(0, 0, 0, col.a * 0.55)
	ci.draw_line(c + Vector2(-0.62, 0.05) * s, c + Vector2(0.62, 0.05) * s, cut, maxf(1.5, 0.08 * s))
	ci.draw_rect(Rect2(c + Vector2(-0.12, -0.02) * s, Vector2(0.24, 0.16) * s), cut, true)
