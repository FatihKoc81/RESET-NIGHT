extends Control
## Çizilen HUD katmanı: yuvarlak radar (düşmanlar + görev hedefi), sağlık/dayanıklılık ve
## silah/mühimmat göstergesi. Kutu yerine ince, yarı saydam öğeler kullanılır.

const ACCENT := Color("#e0453a")
const TEXT := Color(0.96, 0.92, 0.85)
const DIM := Color(0.75, 0.72, 0.68, 0.85)

var _player: Node
var _director: Node
var _shown_health := 100.0

func _ready() -> void:
    set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
    mouse_filter = Control.MOUSE_FILTER_IGNORE
    process_mode = Node.PROCESS_MODE_ALWAYS

func _process(delta: float) -> void:
    if not is_instance_valid(_player):
        _player = get_tree().get_first_node_in_group("player")
    if not is_instance_valid(_director):
        _director = get_tree().get_first_node_in_group("director")
    if is_instance_valid(_player):
        _shown_health = lerpf(_shown_health, float(_player.get("health")), clampf(delta * 3.0, 0.0, 1.0))
    queue_redraw()

func _draw() -> void:
    if not is_instance_valid(_player):
        return
    var k := clampf(size.y / 720.0, 0.75, 1.4)
    var margin := clampf(size.x * 0.018, 12.0, 24.0)
    _draw_radar(Vector2(size.x - margin - 72.0 * k, margin + 72.0 * k), 68.0 * k)
    _draw_vitals(Vector2(margin + 6.0, size.y - margin - 30.0 * k), k)
    _draw_weapon(Vector2(size.x * 0.5, size.y - margin - 8.0 * k), k)

func _draw_radar(center: Vector2, radius: float) -> void:
    draw_circle(center, radius, Color(0.02, 0.03, 0.04, 0.58))
    draw_arc(center, radius, 0.0, TAU, 64, Color(1, 1, 1, 0.28), 2.0, true)
    draw_arc(center, radius * 0.5, 0.0, TAU, 48, Color(1, 1, 1, 0.08), 1.0, true)
    # Görüş konisi.
    var cone := PackedVector2Array([center])
    for i in range(9):
        var a := -PI * 0.5 + lerpf(-0.55, 0.55, float(i) / 8.0)
        cone.append(center + Vector2(cos(a), sin(a)) * radius * 0.92)
    draw_colored_polygon(cone, Color(1, 1, 1, 0.06))
    var basis_inv: Basis = (_player as Node3D).global_transform.basis.inverse()
    var origin: Vector3 = (_player as Node3D).global_position
    var scale_px := radius / 34.0
    for enemy in get_tree().get_nodes_in_group("enemies"):
        if not is_instance_valid(enemy) or bool(enemy.get("dead")):
            continue
        var local: Vector3 = basis_inv * ((enemy as Node3D).global_position - origin)
        var dot := Vector2(local.x, local.z) * scale_px
        if dot.length() < radius - 5.0:
            var boss := (enemy as Node).is_in_group("bosses")
            draw_circle(center + dot, 4.5 if boss else 3.0, ACCENT if boss else Color("#ff9a3c"))
    # Görev hedefi: radar içinde nokta, dışındaysa kenarda ok.
    if is_instance_valid(_director) and _director.has_method("get_objective_position"):
        var target: Vector3 = _director.get_objective_position()
        if target != Vector3.INF:
            var local_t: Vector3 = basis_inv * (target - origin)
            var v := Vector2(local_t.x, local_t.z) * scale_px
            var gold := Color("#ffc94d")
            if v.length() < radius - 8.0:
                draw_circle(center + v, 5.0, gold)
                draw_arc(center + v, 8.0, 0.0, TAU, 24, Color(gold.r, gold.g, gold.b, 0.6), 1.5, true)
            else:
                var dir := v.normalized()
                var tip := center + dir * (radius - 3.0)
                var side := Vector2(-dir.y, dir.x)
                draw_colored_polygon(PackedVector2Array([tip, tip - dir * 12.0 + side * 6.0, tip - dir * 12.0 - side * 6.0]), gold)
    draw_colored_polygon(PackedVector2Array([center + Vector2(0, -7), center + Vector2(5, 5), center + Vector2(0, 2), center + Vector2(-5, 5)]), Color.WHITE)

func _draw_vitals(pos: Vector2, k: float) -> void:
    var font := ThemeDB.fallback_font
    var health := float(_player.get("health"))
    var max_health := maxf(1.0, float(_player.get("max_health")))
    var stamina := float(_player.get("stamina"))
    var ratio := clampf(health / max_health, 0.0, 1.0)
    var w := 230.0 * k
    var fill := Color("#58c46a").lerp(ACCENT, clampf((0.5 - ratio) * 2.0, 0.0, 1.0))
    draw_string(font, pos + Vector2(0, -8.0 * k), "%d" % int(ceil(health)), HORIZONTAL_ALIGNMENT_LEFT, -1, int(22 * k), TEXT)
    draw_string(font, pos + Vector2(42.0 * k, -9.0 * k), "SAĞLIK", HORIZONTAL_ALIGNMENT_LEFT, -1, int(11 * k), DIM)
    var bar := Rect2(pos, Vector2(w, 9.0 * k))
    _skew_bar(bar, 1.0, Color(0, 0, 0, 0.55))
    _skew_bar(bar, clampf(_shown_health / max_health, 0.0, 1.0), Color(1, 1, 1, 0.35))
    _skew_bar(bar, ratio, fill)
    var sbar := Rect2(pos + Vector2(0, 14.0 * k), Vector2(w * 0.72, 4.0 * k))
    _skew_bar(sbar, 1.0, Color(0, 0, 0, 0.5))
    _skew_bar(sbar, clampf(stamina / 100.0, 0.0, 1.0), Color(0.92, 0.94, 0.96, 0.85))

func _skew_bar(rect: Rect2, ratio: float, color: Color) -> void:
    if ratio <= 0.0:
        return
    var sk := rect.size.y * 0.8
    var w := rect.size.x * ratio
    var p := rect.position
    draw_colored_polygon(PackedVector2Array([p + Vector2(sk, 0), p + Vector2(w, 0), p + Vector2(w - sk, rect.size.y), p + Vector2(0, rect.size.y)]), color)

func _draw_weapon(bottom_center: Vector2, k: float) -> void:
    var font := ThemeDB.fallback_font
    var ammo := int(_player.get("shotgun_ammo"))
    var reserve := int(_player.get("shotgun_reserve"))
    var molotov := 0
    var bag := _player.get_node_or_null("InventoryManager")
    if bag != null:
        molotov = int(bag.inventory.get("molotov", 0))
    var y := bottom_center.y
    var x := bottom_center.x - 90.0 * k
    draw_string(font, Vector2(x, y), "%d" % ammo, HORIZONTAL_ALIGNMENT_RIGHT, 60.0 * k, int(30 * k), ACCENT if ammo == 0 else TEXT)
    draw_string(font, Vector2(x + 64.0 * k, y - 2.0 * k), "/ %d" % reserve, HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * k), DIM)
    draw_string(font, Vector2(x + 64.0 * k, y - 22.0 * k), "POMPALI", HORIZONTAL_ALIGNMENT_LEFT, -1, int(10 * k), DIM)
    # Mermi kartuşları: dolu/boş.
    for i in range(4):
        var r := Rect2(Vector2(x + 112.0 * k + i * 9.0 * k, y - 22.0 * k), Vector2(6.0 * k, 16.0 * k))
        draw_rect(r, Color("#d9a441") if i < ammo else Color(1, 1, 1, 0.15), true)
    # Molotof sayısı.
    var mx := x + 160.0 * k
    draw_colored_polygon(PackedVector2Array([Vector2(mx, y - 2.0 * k), Vector2(mx + 10.0 * k, y - 2.0 * k), Vector2(mx + 10.0 * k, y - 14.0 * k), Vector2(mx + 7.0 * k, y - 18.0 * k), Vector2(mx + 7.0 * k, y - 24.0 * k), Vector2(mx + 3.0 * k, y - 24.0 * k), Vector2(mx + 3.0 * k, y - 18.0 * k), Vector2(mx, y - 14.0 * k)]), Color(0.55, 0.75, 0.5, 0.9))
    draw_circle(Vector2(mx + 5.0 * k, y - 27.0 * k), 3.0 * k, Color("#ff9a3c"))
    draw_string(font, Vector2(mx + 15.0 * k, y - 2.0 * k), "x%d" % molotov, HORIZONTAL_ALIGNMENT_LEFT, -1, int(15 * k), TEXT)
