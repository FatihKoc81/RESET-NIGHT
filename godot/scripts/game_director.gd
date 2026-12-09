extends Node
## RESET NIGHT oyun yöneticisi: gece sayacı, dalgalar, skor, ölüm ve şafak (zafer) ekranı.

const NIGHT_LENGTH := 420.0
const SUPPLY_CACHE_GOAL := 3
const SUPPLY_CACHE_REWARD := 750
const SAVE_PATH := "user://save_game.dat"
const RECORD_PATH := "user://records.cfg"
const MENU_SCENE := "res://scenes/ui/MainMenu3D.tscn"
const FX := preload("res://scripts/fx.gd")
const CONE_SHADER := preload("res://shaders/light_cone.gdshader")
## BÖLÜM 1 — İLK GECE: sandıklar → 3 insan saldırgan dalgası → tahliye noktasında dayan.
const CHAPTER_TITLE := "BÖLÜM 1 — İLK GECE"
const WAVE_COUNTS := [5, 7, 9]
const WAVE_BREAK := 7.0
const EXTRACT_POS := Vector3(-29.0, 0.0, -3.0)
const EXTRACT_RADIUS := 4.0
const EXTRACT_HOLD := 25.0
const FINAL_RUSH := 6
enum Stage { CACHES, WAVES, EXTRACT, DONE }

var time_left := NIGHT_LENGTH
var elapsed := 0.0
var finished := false
var won := false
var stage := Stage.CACHES
var wave := 0
var wave_active := false
var wave_break := 0.0
var hold_left := EXTRACT_HOLD
var rush_sent := false
var player_side := "defense"
var kills := 0
var score := 0
var caches_found := 0
var _objective_refresh := 0.0
var _flash_alpha := 0.0
var _phase_timer := 0.0
var _layer: CanvasLayer
var _timer_label: Label
var _stats_label: Label
var _objective_label: Label
var _objective_title: Label
var _phase_label: Label
var _flash: TextureRect
var _low_health := 0.0
var _end_root: Control
var _end_title: Label
var _end_text: Label
var _restart_button: Button
var _fog_env: Environment
var _beacons := {}
var _extract_beacon: Node3D

func _ready() -> void:
    add_to_group("director")
    var manager := get_node_or_null("/root/NetworkManager")
    if is_instance_valid(manager):
        player_side = str(manager.player_side)
    _build_ui()
    var world := get_tree().root.find_child("WorldEnvironment", true, false)
    if world is WorldEnvironment:
        _fog_env = (world as WorldEnvironment).environment
    call_deferred("_place_beacons")
    var intro := CHAPTER_TITLE + "\n" + ("Erzak sandıklarını bul, dalgaları püskürt, tahliye noktasına ulaş." if _defense() else "Savunmanın sandıklarını yağmala, karşı saldırıyı kır, kontrol noktasını tut.")
    var mobile_input := get_node_or_null("/root/MobileInputManager")
    if is_instance_valid(mobile_input) and mobile_input.has_method("has_gamepad") and mobile_input.has_gamepad():
        intro += "\nKOL: Sol çubuk yürü (L3 koş) • Sağ çubuk bak • X/LT vur • RT ateş • B doldur • RB molotof • A ara • ▼ ilk yardım • ▲ fener • Y çanta • START durdur"
    _show_phase(intro, 7.0)
    _update_objective()

func _defense() -> bool:
    return player_side != "attack"

func get_intensity() -> float:
    match stage:
        Stage.CACHES:
            return 0.08 * caches_found
        Stage.WAVES:
            return 0.3 + 0.18 * wave
        _:
            return 0.9

func allows_trickle() -> bool:
    return stage == Stage.CACHES or (stage == Stage.WAVES and not wave_active)

func get_objective_position() -> Vector3:
    var player := get_tree().get_first_node_in_group("player") as Node3D
    if stage == Stage.CACHES:
        var best := Vector3.INF
        for container in get_tree().get_nodes_in_group("loot_containers"):
            if not is_instance_valid(container) or bool(container.get("searched")):
                continue
            var pos: Vector3 = container.global_position
            if best == Vector3.INF or (player != null and player.global_position.distance_to(pos) < player.global_position.distance_to(best)):
                best = pos
        return best
    if stage == Stage.EXTRACT:
        return EXTRACT_POS
    return Vector3.INF

func register_kill(points: int) -> void:
    kills += 1
    score += points

func on_player_hit(amount: float) -> void:
    _flash_alpha = clampf(0.25 + amount / 40.0, 0.25, 0.6)

func player_died() -> void:
    _end(false)

func _process(delta: float) -> void:
    tick(delta)
    _animate_beacons()

func _animate_beacons() -> void:
    var t := Time.get_ticks_msec() * 0.001
    var list: Array = _beacons.values()
    if is_instance_valid(_extract_beacon):
        list.append(_extract_beacon)
    for beacon in list:
        if not is_instance_valid(beacon):
            continue
        var marker := (beacon as Node3D).get_node_or_null("Marker") as Node3D
        if marker != null:
            marker.position.y = float(marker.get_meta("base_y", 1.9)) + sin(t * 2.2) * 0.08
            marker.rotation.y = t * 1.6

## Bölüm mantığı; doğrulama betiği de doğrudan çağırır.
func tick(delta: float) -> void:
    if finished:
        return
    elapsed += delta
    time_left = maxf(1.0, NIGHT_LENGTH - elapsed)
    _objective_refresh -= delta
    if _objective_refresh <= 0.0:
        _objective_refresh = 0.25
        _update_objective()
    match stage:
        Stage.CACHES:
            if caches_found >= SUPPLY_CACHE_GOAL:
                score += SUPPLY_CACHE_REWARD
                stage = Stage.WAVES
                wave_break = 4.0
                _show_phase("SANDIKLAR TAMAM — " + ("SALDIRGANLAR GELİYOR!" if _defense() else "SAVUNMA KARŞI SALDIRIYA GEÇİYOR!"), 4.0)
        Stage.WAVES:
            if wave_active:
                if _wave_alive() == 0:
                    wave_active = false
                    score += 400 * wave
                    if wave >= WAVE_COUNTS.size():
                        stage = Stage.EXTRACT
                        _show_extract_beacon()
                        _show_phase("DALGALAR PÜSKÜRTÜLDÜ — " + ("TAHLİYE NOKTASINA KOŞ!" if _defense() else "KONTROL NOKTASINI ELE GEÇİR!"), 4.5)
                    else:
                        wave_break = WAVE_BREAK
                        _show_phase("DALGA %d TEMİZLENDİ — NEFES AL, MALZEME TOPLA" % wave, 3.5)
            else:
                wave_break -= delta
                if wave_break <= 0.0:
                    wave += 1
                    wave_active = true
                    _show_phase("DALGA %d / %d — %s" % [wave, WAVE_COUNTS.size(), "MASKELİ ÇETE GELİYOR!" if _defense() else "MİLİSLER GELİYOR!"], 3.5)
                    _spawn_wave(int(WAVE_COUNTS[wave - 1]))
        Stage.EXTRACT:
            var player := get_tree().get_first_node_in_group("player") as Node3D
            if player != null:
                var flat := player.global_position - EXTRACT_POS
                flat.y = 0.0
                if flat.length() <= EXTRACT_RADIUS:
                    if not rush_sent:
                        rush_sent = true
                        _show_phase("ŞAFAĞA KADAR DAYAN! SON SALDIRI!", 3.5)
                        _spawn_wave(FINAL_RUSH)
                    hold_left = maxf(0.0, hold_left - delta)
                    if hold_left <= 0.0:
                        stage = Stage.DONE
                        _end(true)
                        return
    var secs := int(ceil(hold_left)) if stage == Stage.EXTRACT else int(elapsed)
    if is_instance_valid(_timer_label):
        _timer_label.text = ("ŞAFAĞA  %02d" % secs) if stage == Stage.EXTRACT else ("GECE  %02d:%02d" % [floori(secs / 60.0), secs % 60])
        _stats_label.text = "ÖLDÜRÜLEN %d   •   SKOR %d" % [kills, score]
    _update_vignette(delta)
    if _phase_timer > 0.0:
        _phase_timer -= delta
        _phase_label.modulate.a = clampf(_phase_timer, 0.0, 1.0)
    if _fog_env != null:
        _fog_env.fog_light_color = Color(0.13, 0.15, 0.20).lerp(Color(0.26, 0.07, 0.08), get_intensity())

## Kenarlardan kırmızı vinyet: darbede parlar, can azken yavaşça nabız atar.
func _update_vignette(delta: float) -> void:
    if _flash == null:
        return
    _flash_alpha = maxf(0.0, _flash_alpha - delta * 0.9)
    var player := get_tree().get_first_node_in_group("player")
    var target := 0.0
    if is_instance_valid(player):
        var ratio := float(player.get("health")) / maxf(1.0, float(player.get("max_health")))
        if ratio < 0.35:
            target = (0.35 - ratio) / 0.35 * (0.55 + 0.25 * sin(elapsed * 5.0))
    _low_health = move_toward(_low_health, target, delta * 2.0)
    _flash.modulate.a = clampf(maxf(_flash_alpha * 1.6, _low_health), 0.0, 1.0)

func _wave_alive() -> int:
    var alive := 0
    for enemy in get_tree().get_nodes_in_group("enemies"):
        if is_instance_valid(enemy) and bool(enemy.get("hunting")):
            alive += 1
    return alive

func _spawn_wave(count: int) -> void:
    var scene := get_tree().current_scene
    if scene == null:
        return
    var spawner := scene.get_node_or_null("EnemySpawner")
    if spawner != null and spawner.has_method("spawn_wave"):
        spawner.spawn_wave(count)

func _update_objective() -> void:
    var found := 0
    var total := 0
    for container in get_tree().get_nodes_in_group("loot_containers"):
        if not is_instance_valid(container):
            continue
        total += 1
        if bool(container.get("searched")):
            found += 1
            if _beacons.has(container):
                var beacon: Node3D = _beacons[container]
                if is_instance_valid(beacon):
                    beacon.queue_free()
                _beacons.erase(container)
    caches_found = found
    if not is_instance_valid(_objective_label):
        return
    # Başlık (GÖREV n/3) ve görev satırı; yön ve mesafe ekrandaki işarette.
    var title := ""
    var text := ""
    match stage:
        Stage.CACHES:
            title = "GÖREV 1/3"
            text = "%s  %d/%d" % ["Erzak sandıklarını ara" if _defense() else "Sandıkları yağmala", found, mini(SUPPLY_CACHE_GOAL, total)]
        Stage.WAVES:
            title = "GÖREV 2/3  •  DALGA %d/%d" % [mini(wave + (0 if wave_active else 1), WAVE_COUNTS.size()), WAVE_COUNTS.size()]
            text = "Saldırganları püskürt" if _defense() else "Karşı saldırıyı kır"
            if wave_active:
                text += "  •  kalan %d" % _wave_alive()
            elif wave < WAVE_COUNTS.size():
                text += "  •  sıradaki dalga %d sn" % int(ceil(wave_break))
        Stage.EXTRACT:
            title = "GÖREV 3/3"
            text = "Tahliye noktasında dayan" if _defense() else "Kontrol noktasını tut"
        _:
            title = CHAPTER_TITLE
            text = "Tamamlandı"
    _objective_title.text = title
    _objective_label.text = text

func _place_beacons() -> void:
    for container in get_tree().get_nodes_in_group("loot_containers"):
        if is_instance_valid(container) and not bool(container.get("searched")):
            var beacon := _make_beacon(Color(1.0, 0.72, 0.25))
            container.add_child(beacon)
            _beacons[container] = beacon

func _show_extract_beacon() -> void:
    var scene := get_tree().current_scene
    if scene == null or is_instance_valid(_extract_beacon):
        return
    _extract_beacon = _make_beacon(Color(0.35, 1.0, 0.5), EXTRACT_RADIUS, 2.6)
    scene.add_child(_extract_beacon)
    _extract_beacon.global_position = EXTRACT_POS

## Göze batmayan görev işareti: yerde parlayan halka, alçak ışık sütunu ve dönen küçük elmas.
func _make_beacon(color: Color, radius: float = 1.0, marker_y: float = 1.9) -> Node3D:
    var root := Node3D.new()
    root.name = "ObjectiveBeacon"
    var ring := Decal.new()
    ring.texture_emission = FX.tinted(FX.ring_texture(), color)
    ring.texture_albedo = FX.ring_texture()
    ring.modulate = Color(color.r * 0.3, color.g * 0.3, color.b * 0.3, 0.6)
    ring.emission_energy = 0.75
    ring.albedo_mix = 1.0
    ring.size = Vector3(radius * 2.2, 1.6, radius * 2.2)
    ring.position.y = 0.2
    ring.upper_fade = 0.2
    ring.lower_fade = 0.2
    root.add_child(ring)
    var column := MeshInstance3D.new()
    var cyl := CylinderMesh.new()
    cyl.top_radius = minf(radius * 0.45, 0.9)
    cyl.bottom_radius = cyl.top_radius
    cyl.height = 2.4
    cyl.radial_segments = 12
    cyl.rings = 1
    cyl.cap_top = false
    cyl.cap_bottom = false
    column.mesh = cyl
    var cm := ShaderMaterial.new()
    cm.shader = CONE_SHADER
    cm.set_shader_parameter("color", color)
    cm.set_shader_parameter("intensity", 0.16)
    cm.set_shader_parameter("height", 2.4)
    column.material_override = cm
    column.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    # Koni gölgelendiricisi üstte parlak: ters çevrilince parlaklık yerde, yukarı doğru söner.
    column.rotation.x = PI
    column.position.y = 1.2
    root.add_child(column)
    var marker := MeshInstance3D.new()
    marker.name = "Marker"
    var gem := SphereMesh.new()
    gem.radius = 0.13
    gem.height = 0.34
    gem.radial_segments = 4
    gem.rings = 2
    marker.mesh = gem
    var mat := StandardMaterial3D.new()
    mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
    mat.albedo_color = Color(color.r * 1.25, color.g * 1.25, color.b * 1.25)
    marker.material_override = mat
    marker.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    marker.position.y = marker_y
    marker.set_meta("base_y", marker_y)
    root.add_child(marker)
    var light := OmniLight3D.new()
    light.light_color = color
    light.light_energy = 0.9
    light.omni_range = maxf(3.0, radius * 1.4)
    light.position.y = 1.0
    root.add_child(light)
    return root

func _show_phase(text: String, seconds: float) -> void:
    if _phase_label == null:
        return
    _phase_label.text = text
    _phase_timer = seconds
    _phase_label.modulate.a = 1.0

func _end(victory: bool) -> void:
    if finished:
        return
    finished = true
    won = victory
    Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
    var survived := int(elapsed)
    var final_score := score + (1500 if victory else 0)
    var best := _save_record(final_score, victory)
    _end_title.text = (CHAPTER_TITLE + " TAMAMLANDI\nŞAFAK DOĞDU") if victory else "ARINMA SENİ ALDI"
    _end_title.add_theme_color_override("font_color", Color("#7fd18b") if victory else Color("#ff5b55"))
    _end_text.text = "Süre: %02d:%02d\nÖldürülen: %d\nSandıklar: %d/%d  •  Dalga: %d/%d\nSkor: %d\nREKOR: %d%s" % [floori(survived / 60.0), survived % 60, kills, caches_found, SUPPLY_CACHE_GOAL, wave, WAVE_COUNTS.size(), final_score, best, "\n\nBölüm 2 yakında." if victory else ""]
    _end_root.visible = true
    if is_instance_valid(_restart_button):
        _restart_button.text = "TEKRAR OYNA" if victory else "TEKRAR DENE"
        _restart_button.call_deferred("grab_focus")
    var saver := get_node_or_null("/root/SaveManager")
    if is_instance_valid(saver):
        saver.set("_busy", true)
    if FileAccess.file_exists(SAVE_PATH):
        DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))
    get_tree().paused = true

func _save_record(final_score: int, victory: bool) -> int:
    var config := ConfigFile.new()
    config.load(RECORD_PATH)
    var best := int(config.get_value("records", "best_score", 0))
    if final_score > best:
        best = final_score
        config.set_value("records", "best_score", best)
    if victory:
        config.set_value("records", "chapter1_done", true)
    config.save(RECORD_PATH)
    return best

func _release_save_lock() -> void:
    var saver := get_node_or_null("/root/SaveManager")
    if is_instance_valid(saver):
        saver.set("_busy", false)

func _restart() -> void:
    _release_save_lock()
    get_tree().paused = false
    get_tree().reload_current_scene()

func _to_menu() -> void:
    _release_save_lock()
    get_tree().paused = false
    get_tree().change_scene_to_file(MENU_SCENE)

# ---------------------------------------------------------------- arayüz

func _build_ui() -> void:
    _layer = CanvasLayer.new()
    _layer.layer = 30
    _layer.process_mode = Node.PROCESS_MODE_ALWAYS
    add_child(_layer)
    var root := Control.new()
    root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    root.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _layer.add_child(root)

    # Hasar vinyeti: ortası saydam, kenarları koyu kırmızı (tam ekran kırmızı perde yerine).
    var gradient := Gradient.new()
    gradient.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
    gradient.colors = PackedColorArray([Color(0.45, 0.0, 0.02, 0.0), Color(0.45, 0.0, 0.02, 0.08), Color(0.42, 0.0, 0.02, 0.88)])
    var vignette := GradientTexture2D.new()
    vignette.gradient = gradient
    vignette.fill = GradientTexture2D.FILL_RADIAL
    vignette.fill_from = Vector2(0.5, 0.5)
    vignette.fill_to = Vector2(1.08, 0.5)
    vignette.width = 128
    vignette.height = 128
    _flash = TextureRect.new()
    _flash.texture = vignette
    _flash.stretch_mode = TextureRect.STRETCH_SCALE
    _flash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
    _flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _flash.modulate.a = 0.0
    root.add_child(_flash)

    _add_crosshair(root)

    # Üst orta: küçük gece sayacı ve skor; sol üst: görev.
    _timer_label = _make_label(root, 19, Color("#f2c078"))
    _timer_label.anchor_left = 0.5
    _timer_label.anchor_right = 0.5
    _timer_label.offset_left = -170.0
    _timer_label.offset_right = 170.0
    _timer_label.offset_top = 14.0
    _timer_label.offset_bottom = 40.0
    _timer_label.text = "GECE  00:00"

    _stats_label = _make_label(root, 12, Color(0.88, 0.84, 0.78, 0.85))
    _stats_label.anchor_left = 0.5
    _stats_label.anchor_right = 0.5
    _stats_label.offset_left = -170.0
    _stats_label.offset_right = 170.0
    _stats_label.offset_top = 40.0
    _stats_label.offset_bottom = 58.0

    _objective_title = _make_label(root, 13, Color("#f2b45a"))
    _objective_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    _objective_title.offset_left = 26.0
    _objective_title.offset_right = 520.0
    _objective_title.offset_top = 18.0
    _objective_title.offset_bottom = 36.0
    var rule := ColorRect.new()
    rule.color = Color(0.95, 0.7, 0.35, 0.5)
    rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
    rule.offset_left = 26.0
    rule.offset_right = 56.0
    rule.offset_top = 38.0
    rule.offset_bottom = 40.0
    root.add_child(rule)
    _objective_label = _make_label(root, 16, Color(0.96, 0.92, 0.86))
    _objective_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
    _objective_label.offset_left = 26.0
    _objective_label.offset_right = 520.0
    _objective_label.offset_top = 42.0
    _objective_label.offset_bottom = 64.0
    _phase_label = _make_label(root, 30, Color("#ff5b55"))
    _phase_label.anchor_left = 0.0
    _phase_label.anchor_right = 1.0
    _phase_label.anchor_top = 0.28
    _phase_label.anchor_bottom = 0.28
    _phase_label.offset_top = 0.0
    _phase_label.offset_bottom = 60.0
    _phase_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _phase_label.modulate.a = 0.0

    _build_end_screen(root)

func _add_crosshair(root: Control) -> void:
    var parts := [Rect2(-12, -1, 7, 2), Rect2(5, -1, 7, 2), Rect2(-1, -12, 2, 7), Rect2(-1, 5, 2, 7)]
    for item in parts:
        var rect: Rect2 = item
        var bar := ColorRect.new()
        bar.color = Color(1.0, 1.0, 1.0, 0.8)
        bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
        bar.anchor_left = 0.5
        bar.anchor_right = 0.5
        bar.anchor_top = 0.5
        bar.anchor_bottom = 0.5
        bar.offset_left = rect.position.x
        bar.offset_top = rect.position.y
        bar.offset_right = rect.end.x
        bar.offset_bottom = rect.end.y
        root.add_child(bar)

func _make_label(parent: Control, font_size: int, color: Color) -> Label:
    var label := Label.new()
    label.mouse_filter = Control.MOUSE_FILTER_IGNORE
    label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    label.add_theme_font_size_override("font_size", font_size)
    label.add_theme_color_override("font_color", color)
    label.add_theme_color_override("font_outline_color", Color(0, 0, 0, 1))
    label.add_theme_constant_override("outline_size", 5)
    parent.add_child(label)
    return label

func _build_end_screen(root: Control) -> void:
    _end_root = Control.new()
    _end_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _end_root.mouse_filter = Control.MOUSE_FILTER_STOP
    _end_root.visible = false
    root.add_child(_end_root)
    var dim := ColorRect.new()
    dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    dim.color = Color(0.0, 0.0, 0.0, 0.72)
    dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
    _end_root.add_child(dim)
    var center := CenterContainer.new()
    center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    _end_root.add_child(center)
    var panel := PanelContainer.new()
    panel.custom_minimum_size = Vector2(440, 0)
    var panel_style := StyleBoxFlat.new()
    panel_style.bg_color = Color("#0b0d11")
    panel_style.border_color = Color("#8b2028")
    panel_style.set_border_width_all(3)
    panel_style.set_corner_radius_all(8)
    panel_style.set_content_margin_all(22)
    panel.add_theme_stylebox_override("panel", panel_style)
    center.add_child(panel)
    var column := VBoxContainer.new()
    column.add_theme_constant_override("separation", 14)
    panel.add_child(column)
    _end_title = Label.new()
    _end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _end_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
    _end_title.add_theme_font_size_override("font_size", 30)
    column.add_child(_end_title)
    _end_text = Label.new()
    _end_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
    _end_text.add_theme_font_size_override("font_size", 19)
    _end_text.add_theme_color_override("font_color", Color("#e8dccf"))
    column.add_child(_end_text)
    _restart_button = _make_button("TEKRAR DENE", _restart)
    column.add_child(_restart_button)
    column.add_child(_make_button("ANA MENÜ", _to_menu))

func _make_button(caption: String, action: Callable) -> Button:
    var button := Button.new()
    button.text = caption
    button.custom_minimum_size = Vector2(0, 62)
    button.add_theme_font_size_override("font_size", 20)
    button.add_theme_color_override("font_color", Color.WHITE)
    for state in ["normal", "hover", "pressed", "focus"]:
        var style := StyleBoxFlat.new()
        style.bg_color = Color("#3a1216") if state != "pressed" else Color("#6b1a20")
        style.border_color = Color("#8b2028")
        style.set_border_width_all(2)
        style.set_corner_radius_all(6)
        button.add_theme_stylebox_override(state, style)
    button.pressed.connect(action)
    return button
