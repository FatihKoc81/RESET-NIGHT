extends Node
## Same-device scene coordinator. Both real player bodies share one physics world;
## two live cameras render that same world without an extra root 3-D draw.
const GraphicsQuality := preload("res://scripts/graphics_quality.gd")
const PLAYER := preload("res://scenes/player/Player3D.tscn")
var players: Array[Node3D] = []
var views: Array[SubViewport] = []
var cameras: Array[Camera3D] = []
var panes: Array[TextureRect] = []
var badges: Array[Label] = []
var details: Array[Label] = []
var notes: Array[Label] = []
var respawn: Array[float] = [0.0, 0.0]
var canvas: CanvasLayer
var panel: Control
var separator: ColorRect
var disconnected: Label
var _owned_pause := false
var _root_disabled := false
var _old_disable := false
var _split_visible := false

func setup(origin: Vector3, facing: float) -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var first := get_tree().get_first_node_in_group("player") as Node3D
	if first == null:
		return
	first.local_slot = 1
	players.append(first)
	LocalGamepad.actors[1] = first
	var second := PLAYER.instantiate() as Node3D
	second.name = "LocalPlayer2"
	second.local_slot = 2
	second.position = origin + Basis(Vector3.UP, facing) * Vector3(1.7, 0.0, 0.0)
	second.rotation.y = facing
	get_parent().add_child(second)
	players.append(second)
	LocalGamepad.actors[2] = second
	_build_views()
	_old_disable = get_viewport().disable_3d
	set_process(true)
	set_physics_process(true)

func _label(parent: Control, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	l.add_theme_color_override("font_shadow_color", Color.BLACK)
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.add_theme_constant_override("outline_size", 5)
	l.add_theme_color_override("font_outline_color", Color("#09111e"))
	parent.add_child(l)
	return l

func _build_views() -> void:
	canvas = CanvasLayer.new()
	canvas.layer = 5
	add_child(canvas)
	panel = Control.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(panel)
	for i in range(2):
		var vp := SubViewport.new()
		vp.world_3d = get_viewport().world_3d
		vp.own_world_3d = false
		vp.audio_listener_enable_3d = false
		vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		GraphicsQuality.configure_viewport(vp, GraphicsQuality.quality())
		add_child(vp)
		views.append(vp)
		var cam := Camera3D.new()
		vp.add_child(cam)
		cam.make_current()
		cameras.append(cam)
		var pane := TextureRect.new()
		pane.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pane.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		pane.stretch_mode = TextureRect.STRETCH_SCALE
		pane.texture = vp.get_texture()
		panel.add_child(pane)
		panes.append(pane)
		var reticle := _label(pane, 24, Color(1,1,1,0.8))
		reticle.name = "Reticle"
		reticle.text = "+"
		reticle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		reticle.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		reticle.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		reticle.size = Vector2(36,36)
		var badge := _label(pane, 19, Color("#ffdb7d") if i == 0 else Color("#9cdcff"))
		badges.append(badge)
		var detail := _label(pane, 19, Color.WHITE)
		details.append(detail)
		var note := _label(pane, 18, Color("#fff2b9"))
		notes.append(note)
		note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	separator = ColorRect.new()
	separator.color = Color("#081019")
	separator.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(separator)
	disconnected = _label(panel, 24, Color("#ffd36a"))
	disconnected.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	disconnected.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	disconnected.text = "Oyun kolu bağlantısı bekleniyor\nYeni kolun bir tuşuna bas veya analog kolunu it"
	disconnected.visible = false
	panel.resized.connect(_layout)
	_layout()
	_set_split(false)

func _layout() -> void:
	if not is_instance_valid(panel):
		return
	var s := panel.size
	if s.x <= 0 or s.y <= 0:
		return
	var half := s.x * 0.5
	for i in range(2):
		var pane := panes[i]
		pane.position = Vector2(half * i, 0)
		pane.size = Vector2(half, s.y)
		# Limit fill rate for phone and Android TV; both views still render live.
		var scale := minf(1.0, 720.0 / maxf(half, s.y))
		views[i].size = Vector2i(maxi(2, roundi(half * scale)), maxi(2, roundi(s.y * scale)))
		var b := badges[i]
		b.position = Vector2(14, 16)
		b.size = Vector2(maxf(1, half - 28), 52)
		details[i].position = Vector2(14, s.y - 66)
		details[i].size = Vector2(maxf(1, half - 28), 52)
		notes[i].position = Vector2(10, s.y - 118)
		notes[i].size = Vector2(maxf(1, half - 20), 46)
		var cross := pane.get_node("Reticle") as Control
		cross.position = pane.size * 0.5 - cross.size * 0.5
	separator.position = Vector2(half - 2, 0)
	separator.size = Vector2(4, s.y)
	disconnected.position = Vector2(0, s.y * 0.43)
	disconnected.size = Vector2(s.x, 70)

func _set_split(on: bool) -> void:
	if not is_instance_valid(canvas):
		return
	_split_visible = on
	canvas.visible = on
	for vp in views:
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	if on and not _root_disabled:
		get_viewport().disable_3d = true
		_root_disabled = true
	elif not on and _root_disabled:
		get_viewport().disable_3d = _old_disable
		_root_disabled = false

func _process(_delta: float) -> void:
	if players.size() != 2 or not LocalGamepad.active:
		return
	var director := get_tree().get_first_node_in_group("director")
	var cinematic := is_instance_valid(director) and bool(director.get("intro_active"))
	var should_show := not cinematic
	if should_show != _split_visible:
		_set_split(should_show)
	if not should_show:
		return
	for i in range(2):
		var p := players[i]
		if not is_instance_valid(p):
			continue
		var source: Camera3D = p.camera
		if is_instance_valid(source):
			var cam := cameras[i]
			cam.global_transform = source.global_transform
			cam.fov = source.fov
			cam.near = source.near
			cam.far = source.far
			cam.cull_mask = source.cull_mask
		var ammo: Array = p.ammo_state(p.weapon_slot)
		badges[i].text = "OYUNCU %d • %s" % [i + 1, LocalGamepad.seat_name(i + 1)]
		details[i].text = "CAN %d/%d  •  ENERJİ %d\nMERMİ %d/%d" % [roundi(p.health), roundi(p.max_health), roundi(p.stamina), int(ammo[0]), int(ammo[2])]
		notes[i].text = LocalGamepad.message(i + 1)
		if is_instance_valid(director) and director.lifeline.visible and notes[i].text.is_empty():
			notes[i].text = director.lifeline.status(p)
	disconnected.visible = LocalGamepad.ready_count() < 2
	if disconnected.visible and not get_tree().paused and not (is_instance_valid(director) and bool(director.get("finished"))):
		get_tree().paused = true
		_owned_pause = true
		LocalGamepad.clear_inputs()
	elif not disconnected.visible and _owned_pause:
		var hud := get_tree().get_first_node_in_group("hud")
		if not is_instance_valid(hud) or not hud.pause_panel.visible:
			get_tree().paused = false
		_owned_pause = false
		LocalGamepad.clear_inputs()

func _physics_process(delta: float) -> void:
	if not LocalGamepad.active or get_tree().paused or players.size() != 2:
		return
	var director := get_tree().get_first_node_in_group("director")
	if not is_instance_valid(director) or director.finished or director.intro_active:
		return
	if players[0].dead and players[1].dead:
		director._end(false)
		return
	for i in range(2):
		var p := players[i]
		if p.dead:
			if respawn[i] <= 0.0:
				respawn[i] = 9.0
			respawn[i] -= delta
			LocalGamepad.notice(i + 1, "Ekip ayakta • Dönüş: %d sn" % ceili(respawn[i]))
			if respawn[i] <= 0.0:
				p.dead = false
				p.health = minf(p.max_health, 65.0)
				p.invulnerable = 2.5
				if is_instance_valid(p._visual()) and p._visual().has_method("revive"):
					p._visual().revive()
				LocalGamepad.notice(i + 1, "Ekibe döndün")

func _exit_tree() -> void:
	if _root_disabled:
		get_viewport().disable_3d = _old_disable
	if _owned_pause:
		get_tree().paused = false
	LocalGamepad.actors.clear()

