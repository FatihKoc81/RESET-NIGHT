extends Area3D
class_name LootContainer3D

@export var search_time := 2.0
@export var container_label := "Sandık"
var searched := false
var searching := false
var search_progress := 0.0
var loot_table := {
    "wood_plank": Vector2i(1, 4),
    "scrap_metal": Vector2i(1, 3),
    "wire_roll": Vector2i(1, 2),
    "cloth": Vector2i(1, 3),
    "alcohol": Vector2i(1, 2)
}

func _ready() -> void:
    add_to_group("loot_containers")
    monitoring = true

var _seeker: Node3D

func begin_search(who: Node3D = null) -> void:
    if searched or searching:
        return
    if NetworkManager.in_match and not NetworkManager.is_host:
        return
    _seeker = who if who != null else get_tree().get_first_node_in_group("player") as Node3D
    searching = true
    search_progress = 0.0

## Oyuncu sandıktan uzaklaşırsa arama yarıda kalır; geri gelince baştan başlar.
const CANCEL_DISTANCE := 3.4

func cancel_search() -> void:
    if not searching:
        return
    searching = false
    search_progress = 0.0

func _process(delta: float) -> void:
    if not searching:
        return
    var player := get_tree().get_first_node_in_group("player") as Node3D
    if not is_instance_valid(_seeker) or _seeker.dead:
        cancel_search()
        return
    if is_instance_valid(player):
        var offset := _seeker.global_position - global_position
        if Vector2(offset.x, offset.z).length() > CANCEL_DISTANCE:
            cancel_search()
            if is_instance_valid(_seeker) and _seeker.has_method("_notify"):
                _seeker._notify("Sandıktan uzaklaştın, arama yarıda kaldı")
            return
    search_progress += delta
    if search_progress >= search_time:
        searching = false
        searched = true
        _open_lid()
        if LocalGamepad.active and is_instance_valid(_seeker):
            _distribute_loot(_seeker)
        elif is_instance_valid(player):
            _distribute_loot(player)

## Kapak açılır, sandık söner: açıldığı uzaktan da anlaşılır.
func _open_lid() -> void:
    var lid := find_child("Kapak", true, false) as Node3D
    if lid == null:
        return
    # Menteşe arka kenarda: kapak geriye devrilir.
    var tween := create_tween()
    tween.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
    tween.tween_property(lid, "rotation_degrees", Vector3(-108.0, 0.0, 0.0), 0.45)

func _distribute_loot(player: Node) -> void:
    var inventory: Node = player.get_node_or_null("InventoryManager")
    if not is_instance_valid(inventory):
        return
    var found: Array[String] = []
    # Her sandıkta işe yarar bir şey var: kartuş ve ilk yardım ya da molotof.
    var shells := randi_range(4, 6)
    var director := get_tree().get_first_node_in_group("director")
    if is_instance_valid(director):
        shells = randi_range(int(director.plan.shells[0]), int(director.plan.shells[1]))
    if player.has_method("add_ammo"):
        player.set("shotgun_reserve", int(player.get("shotgun_reserve")) + shells)
        found.append("%d kartuş" % shells)
    var bonus := "first_aid" if randf() < 0.5 else "molotov"
    if int(inventory.add_item(bonus, 1)) == 0:
        found.append(inventory.ITEMS[bonus].name)
    var sfx := get_node_or_null("/root/Sfx")
    if sfx != null:
        sfx.play("pickup", -4.0)
    var roll_count := randi_range(1, 2)
    var keys: Array = loot_table.keys()
    keys.shuffle()
    for i in range(roll_count):
        var item_id: String = str(keys[i])
        var bounds: Vector2i = loot_table[item_id]
        var amount := randi_range(bounds.x, bounds.y)
        var overflow: int = inventory.add_item(item_id, amount)
        var accepted: int = amount - overflow
        if accepted > 0:
            found.append("%s x%d" % [inventory.ITEMS[item_id].name, accepted])
    if found.is_empty():
        player._notify("Çanta dolu veya sandık boş")
    else:
        player._notify("Bulundu: " + ", ".join(found))

func get_status_text() -> String:
    if searched:
        return "%s (boş)" % container_label
    if searching:
        return "Aranıyor... %d%%" % int(search_progress / search_time * 100.0)
    return "%s — yanına git, otomatik açılır" % container_label
