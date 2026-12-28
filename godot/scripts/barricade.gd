extends StaticBody3D
## Çakma tahta barikat: iki dikme, eğri çakılmış tahtalar ve çapraz destek.

@export var health := 90.0

func _ready() -> void:
    add_child((load("res://assets/gercek/parcalar/barikat.glb") as PackedScene).instantiate())

func burn(amount: float) -> void:
    health -= amount
    if health <= 0.0:
        queue_free()
    else:
        var saver := get_node_or_null("/root/SaveManager")
        if is_instance_valid(saver):
            saver.request_save()
