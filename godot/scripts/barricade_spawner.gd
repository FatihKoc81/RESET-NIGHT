extends Node3D

const BARRICADE := preload("res://scenes/Barricade.tscn")

func _ready() -> void:
    # Evin bahçesi ve sokak kesimleri: [konum, temel yön].
    for item in [[Vector3(8.6, 0, 6.4), 0.15], [Vector3(17.6, 0, 6.8), -0.35], [Vector3(-9.0, 0, -4.6), 0.2], [Vector3(25.5, 0, -3.8), 1.35]]:
        var barrier := BARRICADE.instantiate()
        add_child(barrier)
        barrier.position = item[0]
        barrier.rotation.y = float(item[1]) + randf_range(-0.12, 0.12)
